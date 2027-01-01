//! Asks GitHub for the version of the latest release. Downloads and installs nothing.
use std::time::Duration;

use ureq::tls::{RootCerts, TlsConfig, TlsProvider};

pub const RELEASE_PAGE: &str = concat!(
    "https://github.com/fosterbarnes/",
    env!("CARGO_PKG_NAME"),
    "/releases/latest"
);
const URL: &str = concat!(
    "https://api.github.com/repos/fosterbarnes/",
    env!("CARGO_PKG_NAME"),
    "/releases/latest"
);

/// The newer version, or `None` when this one is current. The error is a message for the user.
pub fn find_newer(current: &str) -> Result<Option<String>, String> {
    let url = URL.to_string();
    // Lets a test answer in place of GitHub.
    #[cfg(debug_assertions)]
    let url = std::env::var("APP_UPDATE_URL").unwrap_or(url);

    let agent: ureq::Agent = ureq::Agent::config_builder()
        .max_redirects(0)
        // GitHub needs a user agent. It says nothing about the user or the PC.
        .user_agent("starter")
        .accept("application/vnd.github+json")
        .timeout_global(Some(Duration::from_secs(10)))
        .tls_config(
            TlsConfig::builder()
                .provider(TlsProvider::NativeTls)
                .root_certs(RootCerts::PlatformVerifier)
                .build(),
        )
        .build()
        .into();
    let mut answer = agent.get(&url).call().map_err(|error| match error {
        ureq::Error::StatusCode(404) => "Nothing has been released yet.".into(),
        ureq::Error::StatusCode(403 | 429) => {
            "GitHub is limiting requests. Try again later.".into()
        }
        ureq::Error::StatusCode(code) => format!("GitHub answered with error {code}."),
        _ => String::from("GitHub could not be reached."),
    })?;
    if answer.status() != 200 {
        return Err(format!(
            "GitHub answered with error {}.",
            answer.status().as_u16()
        ));
    }
    let release = answer
        .body_mut()
        .with_config()
        .limit(1024 * 1024)
        .read_to_vec()
        .ok();
    let release = release.and_then(|body| serde_json::from_slice::<serde_json::Value>(&body).ok());
    let tag = release
        .as_ref()
        .and_then(|release| release["tag_name"].as_str());
    newer(current, tag.ok_or("GitHub sent an unexpected answer.")?)
}

fn newer(current: &str, tag: &str) -> Result<Option<String>, String> {
    let latest = tag.trim_start_matches('v');
    let version = version(latest).ok_or("The latest release has no version number.")?;
    Ok((Some(version) > self::version(current)).then(|| latest.into()))
}

fn version(text: &str) -> Option<[u32; 3]> {
    let parts: Result<Vec<u32>, _> = text.split('.').map(str::parse).collect();
    parts.ok()?.try_into().ok()
}

#[cfg(test)]
mod tests {
    use super::newer;

    #[test]
    fn compares_versions_as_numbers() {
        assert_eq!(newer("0.9.0", "v0.10.0"), Ok(Some("0.10.0".into())));
        assert_eq!(newer("0.10.0", "v0.9.0"), Ok(None));
        assert_eq!(newer("1.2.3", "1.2.3"), Ok(None));
        assert!(newer("1.2.3", "latest").is_err());
    }
}
