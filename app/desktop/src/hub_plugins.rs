//! Hub plugin REST client over `hng_core::net`, backed directly by the official `hng-plugins`
//! crate (`Harmony-NG/harmony-ng`).

pub use hng_core::hub::plugins::Session;
pub use hng_plugins::api::Problem;
pub use hng_plugins::{
    api, compare_versions, devices, fits, library, matter, missing, pair, release_library,
    same_source, shown_size, text, verified_install, Auth, BundledAction, Entry, Installed, Kind,
    Manifest, NoRoom, Offer, OnHub, Pairing, Source, State, Storage, PS3_BD_REMOTE_ID,
    PS3_OUTPUT_ID, RESERVE,
};

use api::Call;
use hng_core::net::{self, Host, NetError, Request};

/// Why a plugin request failed: the Hub could not be reached, or it said no.
#[derive(Debug)]
pub enum PluginError {
    Net(NetError),
    Hub(Problem),
}

impl std::fmt::Display for PluginError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Net(e) => write!(f, "{e}"),
            Self::Hub(e) => write!(f, "{e}"),
        }
    }
}

impl std::error::Error for PluginError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Net(e) => Some(e),
            Self::Hub(e) => Some(e),
        }
    }
}

impl From<NetError> for PluginError {
    fn from(e: NetError) -> Self {
        Self::Net(e)
    }
}

impl From<Problem> for PluginError {
    fn from(e: Problem) -> Self {
        Self::Hub(e)
    }
}

fn map_auth_error(err: hng_core::hub::plugins::PluginError) -> PluginError {
    match err {
        hng_core::hub::plugins::PluginError::Net(e) => PluginError::Net(e),
        hng_core::hub::plugins::PluginError::Hub(p) => {
            use hng_core::hub::plugins::Problem as CoreProblem;
            PluginError::Hub(match p {
                CoreProblem::SignInOff => Problem::SignInOff,
                CoreProblem::SignInNeeded => Problem::SignInNeeded,
                CoreProblem::WrongPassword => Problem::WrongPassword,
                CoreProblem::Locked { seconds } => Problem::Locked { seconds },
                CoreProblem::Refused { status, message } => Problem::Refused { status, message },
                CoreProblem::BadAnswer(msg) => Problem::BadAnswer(msg),
            })
        }
    }
}

fn send(session: &Session, call: &Call) -> Result<net::Response, NetError> {
    session.check_target()?;
    let request = Request {
        method: call.method.as_str(),
        path: call.path,
        token: session.token(),
        json: call.body.as_deref(),
    };
    let response = net::request(&session.host, net::API_PORT, &request, call.timeout)?;
    if response.status == 401 && session.signed_in() {
        session.invalidate();
    }
    Ok(response)
}

/// Sends `call` and reads its answer with `reader`.
pub fn request<T>(
    session: &Session,
    call: Call,
    reader: impl FnOnce(u16, &[u8]) -> Result<T, Problem>,
) -> Result<T, PluginError> {
    let response = send(session, &call)?;
    Ok(reader(response.status, &response.body)?)
}

fn done(_: serde_json::Value) {}

/// Whether the Hub's authentication is on, and what an unsigned caller is.
pub fn auth(host: &Host) -> Result<Auth, PluginError> {
    request(&Session::open(host.clone()), api::auth_me(), api::read_auth)
}

/// Signs in; the session lasts 24 hours on the Hub.
pub fn sign_in(host: &Host, username: &str, password: &str) -> Result<Session, PluginError> {
    hng_core::hub::plugins::sign_in(host, username, password).map_err(map_auth_error)
}

/// Turns the Hub's authentication on with this admin account, then signs in with it.
pub fn turn_on_sign_in(
    host: &Host,
    username: &str,
    password: &str,
) -> Result<Session, PluginError> {
    hng_core::hub::plugins::turn_on_sign_in(host, username, password).map_err(map_auth_error)
}

/// What the Hub has, and its free space.
pub fn on_hub(session: &Session) -> Result<OnHub, PluginError> {
    request(session, api::on_hub(), |status, body| {
        OnHub::inventory(&api::read::<serde_json::Value>(status, body)?)
            .map_err(|e| Problem::BadAnswer(e.to_string()))
    })
}

/// The Hub's marketplace: what its repositories list.
pub fn marketplace(session: &Session) -> Result<Vec<Offer>, PluginError> {
    request(session, api::marketplace(), api::read_marketplace)
}

/// Installs or updates `offer`: the Hub downloads and checks the archive itself.
pub fn install(session: &Session, offer: &Offer) -> Result<(), PluginError> {
    request(session, api::install(offer), api::read_install)
}

pub fn activate_bundled(
    session: &Session,
    id: &str,
    action: BundledAction,
) -> Result<(), PluginError> {
    request(
        session,
        api::activate_bundled(id, action),
        api::read_install,
    )
}

/// Removes the plugin and its saved data, including pairing keys.
pub fn remove(session: &Session, id: &str) -> Result<(), PluginError> {
    request(session, api::remove(id), api::read).map(done)
}

/// Restarts a plugin (stop, then start).
pub fn restart(session: &Session, id: &str) -> Result<(), PluginError> {
    request(session, api::restart(id), api::read).map(done)
}
