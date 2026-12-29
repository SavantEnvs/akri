#![no_main]
use akri_shared::akri::configuration::Configuration;
use libfuzzer_sys::{fuzz_target, Corpus};

// Configuration CRD as the Kubernetes API (JSON) or a manifest (YAML) delivers it.
fuzz_target!(|data: &[u8]| -> Corpus {
    let json = serde_json::from_slice::<Configuration>(data);
    let Ok(text) = std::str::from_utf8(data) else {
        return if json.is_ok() { Corpus::Keep } else { Corpus::Reject };
    };
    let yaml = serde_yaml::from_str::<Configuration>(text);
    if let Ok(c) = json.as_ref().ok().or(yaml.as_ref().ok()).ok_or(()) {
        // Round-trip: a parsed object must serialize back.
        let _ = serde_json::to_vec(c).unwrap();
    }
    Corpus::Keep
});
