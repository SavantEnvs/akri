#![no_main]
use libfuzzer_sys::{fuzz_target, Corpus};

fuzz_target!(|data: &[u8]| -> Corpus {
    // The udev rule is a Rust &str in Akri (a string in the Configuration's discovery properties).
    let Ok(rule) = std::str::from_utf8(data) else {
        return Corpus::Reject;
    };
    akri_mayhem_fuzz::discovery_impl::parse(rule);
    Corpus::Keep
});
