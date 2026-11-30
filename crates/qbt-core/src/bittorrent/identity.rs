//! Other clients' identities for trackers that only admit whitelisted
//! clients (`advanced.tracker_identities`). A tracker on such a list is
//! told the chosen client's peer ID and `User-Agent` in announces and
//! scrapes; peers and other trackers still see qBit NeoRS.
//!
//! The peer IDs follow each client's own generator (prefix and the
//! characters of the random part), so they look like that client's to a
//! tracker that inspects them. The random part stays the same for the run,
//! as a real client's does.

use std::sync::OnceLock;

use librqbit::TrackerIdentity;
use librqbit::dht::Id20;

use crate::prefs::{SpoofedClient, TrackerIdentityRule};

/// What one client sends (checked against each client's source at the
/// version named).
struct ClientSpec {
    /// The first eight bytes of the peer ID, e.g. `-qB5310-`.
    prefix: &'static str,
    suffix: Suffix,
    user_agent: &'static str,
}

/// How a client fills the last twelve bytes of its peer ID.
#[derive(Clone, Copy)]
enum Suffix {
    /// libtorrent's `url_random` (qBittorrent, Deluge).
    UrlRandom,
    /// Transmission's `tr_peerIdInit`: eleven random `0-9a-z`, then a check
    /// character that makes the twelve indices sum to a multiple of 36.
    Transmission,
    /// rTorrent: random bytes.
    Binary,
}

const URL_RANDOM: &[u8] = b"0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-_.!~*()";
const BASE36: &[u8] = b"0123456789abcdefghijklmnopqrstuvwxyz";

fn spec(client: SpoofedClient) -> ClientSpec {
    match client {
        // libtorrent's fingerprint for QBT_COMPAT_VERSION.
        SpoofedClient::QBittorrent => ClientSpec { prefix: "-qB5310-", suffix: Suffix::UrlRandom, user_agent: "qBittorrent/5.3.1" },
        // 2.2.0 (`core.py` `_create_peer_id`: `s` = stable); libtorrent 2.0.11.
        SpoofedClient::Deluge => {
            ClientSpec { prefix: "-DE220s-", suffix: Suffix::UrlRandom, user_agent: "Deluge/2.2.0 libtorrent/2.0.11.0" }
        }
        // 4.1.4 (`TR_PEER_ID_PREFIX`, `TR_NAME "/" SHORT_VERSION_STRING`).
        SpoofedClient::Transmission => {
            ClientSpec { prefix: "-TR4140-", suffix: Suffix::Transmission, user_agent: "Transmission/4.1.4" }
        }
        // 0.9.8 with libtorrent 0.13.8, the release most whitelists name.
        SpoofedClient::RTorrent => ClientSpec { prefix: "-lt0D80-", suffix: Suffix::Binary, user_agent: "rtorrent/0.9.8/0.13.8" },
    }
}

const CLIENTS: usize = 4;

fn index(client: SpoofedClient) -> usize {
    match client {
        SpoofedClient::QBittorrent => 0,
        SpoofedClient::Deluge => 1,
        SpoofedClient::Transmission => 2,
        SpoofedClient::RTorrent => 3,
    }
}

fn random_suffix(suffix: Suffix) -> [u8; 12] {
    let mut out = [0u8; 12];
    match suffix {
        Suffix::UrlRandom => out.iter_mut().for_each(|b| *b = URL_RANDOM[rand::random_range(0..URL_RANDOM.len())]),
        Suffix::Binary => out.iter_mut().for_each(|b| *b = rand::random()),
        Suffix::Transmission => {
            let mut sum = 0;
            for b in &mut out[..11] {
                let i = rand::random_range(0..BASE36.len());
                sum += i;
                *b = BASE36[i];
            }
            out[11] = BASE36[(36 - sum % 36) % 36];
        }
    }
    out
}

/// The client's peer ID for this run.
fn peer_id(client: SpoofedClient) -> Id20 {
    static IDS: [OnceLock<Id20>; CLIENTS] = [const { OnceLock::new() }; CLIENTS];
    *IDS[index(client)].get_or_init(|| {
        let s = spec(client);
        let mut id = [0u8; 20];
        id[..8].copy_from_slice(s.prefix.as_bytes());
        id[8..].copy_from_slice(&random_suffix(s.suffix));
        Id20::new(id)
    })
}

/// The engine's overrides for the configured rules, one per client in use.
pub(crate) fn tracker_overrides(rules: &[TrackerIdentityRule]) -> Vec<TrackerIdentity> {
    let mut out: Vec<(SpoofedClient, TrackerIdentity)> = Vec::new();
    for rule in rules {
        let host = rule.host.trim().trim_end_matches('.').to_ascii_lowercase();
        if host.is_empty() {
            continue;
        }
        match out.iter_mut().find(|(c, _)| *c == rule.client) {
            Some((_, o)) => {
                if !o.hosts.contains(&host) {
                    o.hosts.push(host);
                }
            }
            None => out.push((
                rule.client,
                TrackerIdentity {
                    hosts: vec![host],
                    peer_id: peer_id(rule.client),
                    user_agent: spec(rule.client).user_agent.to_owned(),
                },
            )),
        }
    }
    out.into_iter().map(|(_, o)| o).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    const ALL: [SpoofedClient; CLIENTS] =
        [SpoofedClient::QBittorrent, SpoofedClient::Deluge, SpoofedClient::Transmission, SpoofedClient::RTorrent];

    #[test]
    fn peer_ids_look_like_the_clients_own() {
        for c in ALL {
            let s = spec(c);
            assert_eq!(s.prefix.len(), 8, "{c:?}");
            let id = peer_id(c);
            assert_eq!(&id.0[..8], s.prefix.as_bytes());
            assert_eq!(peer_id(c), id, "stable for the run");
        }
        assert!(ALL.iter().enumerate().all(|(i, c)| index(*c) == i));
    }

    #[test]
    fn suffixes_use_each_clients_characters() {
        for _ in 0..200 {
            assert!(random_suffix(Suffix::UrlRandom).iter().all(|b| URL_RANDOM.contains(b)));
            let tr = random_suffix(Suffix::Transmission);
            assert!(tr.iter().all(|b| BASE36.contains(b)));
            let sum: usize = tr.iter().map(|b| BASE36.iter().position(|c| c == b).unwrap()).sum();
            assert_eq!(sum % 36, 0, "Transmission's check character");
        }
    }

    #[test]
    fn qbittorrent_matches_the_compatible_version() {
        let v = crate::model::QBT_COMPAT_VERSION;
        let s = spec(SpoofedClient::QBittorrent);
        assert_eq!(s.prefix, format!("-qB{}0-", v.replace('.', "")));
        assert_eq!(s.user_agent, format!("qBittorrent/{v}"));
    }

    #[test]
    fn rules_group_by_client() {
        let rule = |host: &str, client| TrackerIdentityRule { host: host.into(), client };
        let o = tracker_overrides(&[
            rule(" Tracker.Example.org. ", SpoofedClient::QBittorrent),
            rule("", SpoofedClient::Deluge),
            rule("b.example", SpoofedClient::Transmission),
            rule("c.example", SpoofedClient::QBittorrent),
            rule("tracker.example.org", SpoofedClient::QBittorrent),
        ]);
        assert_eq!(o.len(), 2);
        assert_eq!(o[0].hosts, ["tracker.example.org", "c.example"]);
        assert_eq!(o[0].user_agent, "qBittorrent/5.3.1");
        assert_eq!(o[1].hosts, ["b.example"]);
        let url = |s: &str| url::Url::parse(s).unwrap();
        assert!(o[0].applies_to(&url("https://TRACKER.example.org/announce?passkey=x")));
        assert!(o[0].applies_to(&url("udp://tracker.example.org:80")));
        assert!(!o[0].applies_to(&url("https://other.example.org/announce")));
    }
}
