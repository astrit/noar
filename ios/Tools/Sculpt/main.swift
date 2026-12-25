import Foundation
let out = CommandLine.arguments[1]
for f in allModels() { f().write(out) }
vehicles(out); merc(out)
for f in dogs() + hens() { f().write(out) }
// lighter copies for the run, where dozens are on screen at once
let light: [(Float, [() -> Mesh])] = [
    (1.7, [mummyHead, mummyTorso, mummyUpperArm, mummyForearm, mummyLeg, anubis, sphinx, statueKing, lion, camel, column, columnBroken, lintel, sarcophagus, coffinLid, blockC, obelisk, brazier, pot, crate, chest, scroll, ankh, heart, eyeOfHorus]),
    (2.3, [scarab]),
]
for (k, list) in light { lodScale = k; for f in list { var m = f(); m.name += "_lo"; m.write(out) } }
people(out)
