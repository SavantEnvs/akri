#![no_main]
use akri_debug_echo::discovery_handler::DebugEchoDiscoveryDetails;
use akri_onvif::discovery_handler::OnvifDiscoveryDetails;
use akri_udev::discovery_handler::UdevDiscoveryDetails;
use libfuzzer_sys::{fuzz_target, Corpus};

// `discoveryProperties` of a Configuration reach each discovery handler as a YAML string
// (`serde_yaml::from_str::<…DiscoveryDetails>`). The first byte only selects the handler.
fuzz_target!(|data: &[u8]| -> Corpus {
    let Some((sel, rest)) = data.split_first() else {
        return Corpus::Reject;
    };
    let Ok(text) = std::str::from_utf8(rest) else {
        return Corpus::Reject;
    };
    match sel % 3 {
        0 => {
            let _ = serde_yaml::from_str::<OnvifDiscoveryDetails>(text);
        }
        1 => {
            let _ = serde_yaml::from_str::<UdevDiscoveryDetails>(text);
        }
        _ => {
            let _ = serde_yaml::from_str::<DebugEchoDiscoveryDetails>(text);
        }
    }
    Corpus::Keep
});
