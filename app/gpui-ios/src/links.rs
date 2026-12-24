//! Which release page the app opens. The address comes from the Hub, so it can be anything.

/// A page of the project on GitHub. `PageLink.java` has the same rule for the Android app.
pub fn project_page(url: &str) -> bool {
    let Ok(uri) = url.parse::<ureq::http::Uri>() else {
        return false;
    };
    // The whole authority: no user, and no port but the usual one.
    let github = uri.authority().is_some_and(|a| {
        ["github.com", "github.com:443"]
            .iter()
            .any(|host| a.as_str().eq_ignore_ascii_case(host))
    });
    let path = uri.path();
    if uri.scheme_str() != Some("https")
        || !github
        || path.contains("..")
        || path.contains("//")
        || !path
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b"-_./+".contains(&b))
    {
        return false;
    }
    let mut parts = path.split('/').skip(1);
    match (parts.next(), parts.next()) {
        (Some("Harmony-NG"), Some(repository)) => !repository.is_empty(),
        (Some("avias8" | "iranl"), Some(repository)) => repository == "harmony-ng",
        _ => false,
    }
}

#[cfg(test)]
mod tests {
    use super::project_page;

    #[test]
    fn only_the_projects_own_pages_open() {
        for url in [
            "https://github.com/Harmony-NG/harmony-ng/releases/tag/v4.1.2",
            "https://github.com/Harmony-NG/harmony-ng/commit/0123456789abcdef",
            "https://github.com/Harmony-NG/harmony-ng-apps",
            "https://GitHub.com:443/Harmony-NG/harmony-ng/",
            "https://github.com/avias8/harmony-ng/releases",
            "https://github.com/iranl/harmony-ng/releases/tag/v4.0.3",
        ] {
            assert!(project_page(url), "{url}");
        }
        for url in [
            "",
            "github.com/Harmony-NG/harmony-ng",
            "http://github.com/Harmony-NG/harmony-ng",
            "tel:0123456789",
            "javascript:alert(1)",
            "https://example.invalid/Harmony-NG/harmony-ng",
            "https://github.com.example.invalid/Harmony-NG/harmony-ng",
            "https://github.com@example.invalid/Harmony-NG/harmony-ng",
            "https://user@github.com/Harmony-NG/harmony-ng",
            "https://github.com:444/Harmony-NG/harmony-ng",
            "https://github.com/",
            "https://github.com/Harmony-NG",
            "https://github.com/Harmony-NG/",
            "https://github.com/Harmony-NG-copy/harmony-ng",
            "https://github.com/other/harmony-ng",
            "https://github.com/avias8/harmony-ng-copy",
            "https://github.com/Harmony-NG/harmony-ng/../../other/repository",
            "https://github.com/Harmony-NG/%2e%2e/other/repository",
            "https://github.com/Harmony-NG//harmony-ng",
            "https://github.com\\@example.invalid/Harmony-NG/harmony-ng",
        ] {
            assert!(!project_page(url), "{url}");
        }
    }
}
