# ADR 0048 — Offline photo locations

Status: Accepted · 2026-12-16

## Context

A user can group existing photos by where they were taken. A map service or remote geocoder
would disclose location or viewport information and require a network connection. Device
position cannot establish where an existing photo was taken. Location reading starts only
when enabled and follows [local observations](0046-local-photo-observations.md).

## Decision

Read the primary EXIF GPS latitude and longitude and their direction references for JPEG,
PNG, WebP and TIFF. The media adapter reads JPEG headers without decoding pixels and limits
metadata to 4 MiB. Missing coordinates produce an untagged observation. Incomplete pairs,
zero denominators and out-of-range values are skipped. Store signed degrees to five decimal
places locally, keyed to the asset, location, source generation, pipeline and run.

Use [Natural Earth 5.1.2](https://github.com/nvkelso/natural-earth-vector/releases/tag/v5.1.2)
under its [public-domain terms](https://www.naturalearthdata.com/about/terms-of-use/).

- Derive the outline from [1:110m land](https://www.naturalearthdata.com/downloads/110m-physical-vectors/110m-land/).
  Supplement it with the [1:10m rivers](https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-rivers-lake-centerlines/)
  and [lakes](https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-lakes/) for inland views.
  Keep features spanning at least 1.3° for rivers or 0.33° for lakes. Simplify lines to 0.06°
  and rings to 0.05°, omit parts smaller than 0.23° and store integer millidegrees.
  The physical map omits political boundaries.
- Derive the local gazetteer from [1:10m populated places](https://www.naturalearthdata.com/downloads/10m-cultural-vectors/10m-populated-places/).
  Retain identifiers, coordinates and English, Chinese and Japanese labels. Search a latitude band,
  then compare great-circle distances. A place within 35 km is an approximate nearby settlement.
  Otherwise use a 0.1-degree grid cell. Only the information sheet displays the recorded GPS fix.
- Return at most 96 groups per page. Counts include tagged file locations in the active library.
  Filtering also applies the current scope and the selected observation cutoff. A saved rule uses
  the latest results each time it opens. Clearing the index removes stored fixes and grouping
  results. A saved place condition retains its selected area independently.

The Places album and the gallery [filter dialog](https://m3.material.io/components/dialogs/overview)
share a paged location view and map. Settings manages indexing and removal. The album uses the ordinary gallery for the
selected area. The filter keeps the surrounding query and requires confirmation. Flutter's installed [InteractiveViewer](https://api.flutter.dev/flutter/widgets/InteractiveViewer-class.html)
and TransformationController own map gestures and zoom. The SDK provides no offline basemap.
A [CustomPainter](https://api.flutter.dev/flutter/rendering/CustomPainter-class.html) draws only
the bundled land outline. Material buttons on that projection and a scrollable list offer the
same places, including those obscured by nearby pins. Fit the visible groups when opening or
changing pages. Preserve manual zoom across layout changes. Place labels yield to markers, map
controls and preceding labels. The selected place has priority.

## Consequences and verification

Name coverage and coastlines are approximate. A nearby city can be in another jurisdiction.
Photos without GPS stay available in ordinary browsing. Check signed values, malformed EXIF,
scope intersection, later observations, source replacement, disabling, erasure, offline interaction
and rule replay. Original media and device location remain outside this index's write authority.

Replacing the gazetteer, grid or distance threshold requires a new pipeline identity. Preserve
saved area identities or migrate them explicitly. Removing the reader retires only its derived
results and must keep location-constrained rules from returning unfiltered photos.
