//! The settings and the presets of `effect.json`.

use serde_json::Value;

#[test]
fn every_value_of_a_preset_is_one_its_setting_takes() {
    let effect: Value = serde_json::from_str(include_str!("../effect.json")).unwrap();
    let settings = effect["settings"].as_array().unwrap();
    for preset in effect["presets"].as_array().unwrap() {
        for (key, value) in preset["values"].as_object().unwrap() {
            let control = &settings.iter().find(|s| s["key"] == **key).unwrap()["control"];
            let text = value.as_str().unwrap();
            let good = match control["type"].as_str().unwrap() {
                "number" => {
                    let number: f64 = text.parse().unwrap();
                    (control["min"].as_f64().unwrap()..=control["max"].as_f64().unwrap())
                        .contains(&number)
                }
                "color" => text.len() == 9 && u32::from_str_radix(&text[1..], 16).is_ok(),
                _ => control["options"]
                    .as_array()
                    .unwrap()
                    .iter()
                    .any(|o| o["value"] == text),
            };
            assert!(good, "{}: {key} is {text}", preset["label"]["en"]);
        }
    }
    for part in settings.iter().chain(effect["presets"].as_array().unwrap()) {
        assert!(part["label"]["en"].is_string() && part["label"]["fr"].is_string());
    }
}
