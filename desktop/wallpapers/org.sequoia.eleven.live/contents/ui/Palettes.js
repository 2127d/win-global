// SPDX-License-Identifier: MIT
.pragma library

// Stable IDs keep existing desktop configuration independent of menu order.
var choices = [
    { id: "blue", name: "Blue Hour", hue: 0, saturation: 1 },
    { id: "violet", name: "Violet", hue: 0.14, saturation: 1 },
    { id: "rose", name: "Rose", hue: 0.31, saturation: 0.90 },
    { id: "amber", name: "Amber", hue: 0.51, spread: -0.55, saturation: 0.90 },
    { id: "emerald", name: "Emerald", hue: -0.24, saturation: 0.85 },
    { id: "teal", name: "Teal", hue: -0.12, saturation: 0.85 },
    { id: "graphite", name: "Graphite", hue: 0, saturation: 0.04 }
];
function find(id) { return choices.find(p => p.id === id) || choices[0]; }
