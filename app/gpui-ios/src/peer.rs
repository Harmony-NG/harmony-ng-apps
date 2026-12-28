//! Is the device at a saved address still the Hub that was saved there? Asked before a password
//! goes out: an address can pass to another device. Before a sign-in, only the Hub's mDNS answer
//! names it (docs/API.md 1.11). That tells Hubs apart on a trusted network, as in the desktop
//! Companion. It is no proof against someone who forges the answer.

use hng_hub_account::{PORT, Target};
use sha2::{Digest, Sha256};

use crate::hub::{HubError, HubResult};
use crate::store;

/// Why a sign-in stopped. The person can go on, knowing it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Doubt {
    /// Another Hub answers at the address.
    Other,
    /// Nothing there says which Hub it is.
    Unknown,
}

/// The Hub a password is for.
#[derive(Clone, Debug, Default)]
pub struct Peer {
    /// Its factory id. None before the first sign-in: any Hub will do.
    unit: Option<String>,
    accepted: Option<Doubt>,
}

impl Peer {
    /// The Hub saved at `origin`, with the doubt the person accepted, if any.
    pub fn saved(origin: &str, accepted: Option<Doubt>) -> Self {
        Peer {
            unit: store::saved_unit(origin),
            accepted,
        }
    }

    /// Before the password is sent.
    pub fn check(&self, origin: &str) -> HubResult<()> {
        self.settle(|unit| find(origin, unit))
    }

    /// Once the Hub gave its own `hub_id` (`GET /api/status`).
    pub fn check_id(&self, id: Option<&str>) -> HubResult<()> {
        self.settle(|unit| if id == Some(unit) { Ok(()) } else { Err(Doubt::Other) })
    }

    fn settle(&self, find: impl FnOnce(&str) -> Result<(), Doubt>) -> HubResult<()> {
        let Some(unit) = &self.unit else {
            return Ok(());
        };
        match find(unit) {
            // Who accepts another Hub also accepts one that does not name itself.
            Err(doubt) if self.accepted != Some(doubt) && self.accepted != Some(Doubt::Other) => {
                Err(HubError::Doubtful(doubt))
            }
            _ => Ok(()),
        }
    }
}

fn find(origin: &str, unit: &str) -> Result<(), Doubt> {
    if cfg!(all(target_os = "android", feature = "lab")) {
        return Ok(());
    }
    let url = origin
        .parse::<ureq::http::Uri>()
        .map_err(|_| Doubt::Unknown)?;
    // The certificate already ties the name to its server.
    if url.scheme_str() == Some("https") {
        return Ok(());
    }
    // The mDNS answer is about the Hub's own port only.
    if url.port_u16() != Some(PORT) {
        return Err(Doubt::Unknown);
    }
    match Target::select(url.host().unwrap_or_default(), None) {
        Ok(hub) if hub.matches_factory_digest(&Sha256::digest(unit).into()) => Ok(()),
        Ok(hub) if hub.identified() => Err(Doubt::Other),
        _ => Err(Doubt::Unknown),
    }
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;

    pub(crate) fn peer(unit: &str, accepted: Option<Doubt>) -> Peer {
        Peer {
            unit: Some(unit.into()),
            accepted,
        }
    }

    #[test]
    fn a_doubt_stops_until_the_person_accepts_it() {
        let stopped = |accepted, doubt| {
            peer("a", accepted).settle(|_| Err(doubt)) == Err(HubError::Doubtful(doubt))
        };
        assert!(stopped(None, Doubt::Other));
        assert!(stopped(None, Doubt::Unknown));
        assert!(stopped(Some(Doubt::Unknown), Doubt::Other));
        assert!(!stopped(Some(Doubt::Unknown), Doubt::Unknown));
        assert!(!stopped(Some(Doubt::Other), Doubt::Other));
        assert!(!stopped(Some(Doubt::Other), Doubt::Unknown));
        assert_eq!(peer("a", None).settle(|_| Ok(())), Ok(()));
        assert_eq!(Peer::default().settle(|_| Err(Doubt::Other)), Ok(()));
    }

    #[test]
    fn only_the_hub_port_or_a_certificate_can_confirm() {
        // Neither asks the network.
        assert_eq!(find("http://127.0.0.1:18189", "a"), Err(Doubt::Unknown));
        assert_eq!(find("https://hub.example:443", "a"), Ok(()));
    }
}
