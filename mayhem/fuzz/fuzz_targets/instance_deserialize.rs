#![no_main]
use akri_shared::akri::instance::Instance;
use libfuzzer_sys::{fuzz_target, Corpus};

// Instance CRD as the Kubernetes API (JSON) or a manifest (YAML) delivers it.
fuzz_target!(|data: &[u8]| -> Corpus {
    let json = serde_json::from_slice::<Instance>(data);
    let Ok(text) = std::str::from_utf8(data) else {
        return if json.is_ok() { Corpus::Keep } else { Corpus::Reject };
    };
    let yaml = serde_yaml::from_str::<Instance>(text);
    if let Ok(i) = json.as_ref().ok().or(yaml.as_ref().ok()).ok_or(()) {
        let _ = serde_json::to_vec(i).unwrap();
    }
    Corpus::Keep
});
