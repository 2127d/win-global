// SPDX-License-Identifier: MIT
.pragma library

// Use the displayed percentage, never the slider's fraction of its maximum.
function percent(volume) {
    const value = Number(volume);
    return Number.isFinite(value) ? Math.max(0, Math.round(value)) : 0;
}
function forVolume(volume, muted) {
    const level = percent(volume);
    if (muted || level === 0) return "audio-volume-muted";
    if (level <= 20) return "audio-volume-low";
    if (level <= 50) return "audio-volume-medium";
    if (level <= 80) return "audio-volume-high";
    if (level <= 100) return "audio-volume-high-warning";
    return "audio-volume-high-danger";
}
function color(volume, muted, normalColor) {
    const level = percent(volume);
    if (muted || level <= 80) return normalColor;
    return level <= 100 ? "#f67400" : "#da4453";
}
