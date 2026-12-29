// Fuzz-only shim crate. akri-udev keeps `discovery_impl::parse_udev_rule` private, so the upstream
// sources are compiled in here unchanged (`include!`) and a public wrapper is added in the same module.
// `udev_rule_grammar.pest` is copied next to this file by mayhem/build.sh (pest_derive resolves it
// relative to this crate's src/).
extern crate pest;
#[macro_use]
extern crate pest_derive;

mod wrappers {
    include!("../../../discovery-handlers/udev/src/wrappers.rs");
}

pub mod discovery_impl {
    include!("../../../discovery-handlers/udev/src/discovery_impl.rs");

    /// Entry used by the harness: parse a udev rule string with upstream's own parser.
    pub fn parse(rule: &str) -> bool {
        parse_udev_rule(rule).is_ok()
    }
}

/// Build-time LeakSanitizer off-switch (SPEC §6.2 item 15): ASan and UBSan stay active.
#[unsafe(no_mangle)]
pub extern "C" fn __lsan_is_turned_off() -> i32 {
    1
}
