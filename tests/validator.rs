// SPDX-License-Identifier: GPL-2.0-or-later
//! Bootstrap the v1 pack check with the real Core validator and typed messages.
//! Read only the candidate file so embedded English cannot repair an incomplete pack.

use rpt_advanced_core::messages::{Message, MessageCatalog};
use std::{env, fs};

fn main() {
    let path = env::args_os().nth(1).expect("required en-US.ftl path");
    let english = fs::read_to_string(path).expect("read the required en-US catalog");
    let catalog = MessageCatalog::from_sources("en-US", &english, None)
        .expect("invalid or incomplete v1 English catalog");

    // Exercise the typed argument in all three forms without freezing the wording.
    let peer = "506316";
    let forms = catalog
        .format(&Message::PeerConnectedLocal { peer })
        .unwrap();
    for form in [forms.text, forms.tts, forms.morse] {
        assert!(form.contains(peer));
    }
    let baseline = catalog.format(&Message::NoLinks).unwrap();
    for overlay in [None, Some("!!!")] {
        let optional = MessageCatalog::from_sources("fr-CA", &english, overlay).unwrap();
        assert_eq!(optional.format(&Message::NoLinks).unwrap(), baseline);
    }
    let partial = MessageCatalog::from_sources(
        "fr-CA",
        &english,
        Some("no-links =\n    .text = Test overlay\n"),
    )
    .unwrap();
    let localized = partial.format(&Message::NoLinks).unwrap();
    assert_eq!(localized.text, "Test overlay");
    assert_eq!(localized.tts, baseline.tts);
    assert_eq!(localized.morse, baseline.morse);

    // The lifecycle test compares the same consumer's output across package changes.
    println!("{baseline:?}");
}
