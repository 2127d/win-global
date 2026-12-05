# Private annotation engine

Source: kImageAnnotator v0.7.0, https://github.com/ksnip/kImageAnnotator/tree/v0.7.0
Upstream source tree: b5c341096afae65d76571f7df781d67eef907365.
Upstream license: LGPL-3.0-or-later; see LICENSE and individual source headers
(including files with GPL notices). All notices are retained.

This source is linked statically into the private Gwenview library. It does not replace
or modify the system library. The small custom CMakeLists.txt builds the upstream
source and resources, without its standalone example or installation targets.

Local changes add normalized per-item erasure masks, preserve them when copying
and transforming annotations, clip all annotation painting and text children,
and record brush gestures / whole-item removal on the existing native undo stack.
The base image is never erased. Unmodified upstream source is retained so the
editor and its dependency can be rebuilt together on supported platforms.
