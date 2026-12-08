// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation

/// 64 x 64 stills whose metadata containers disagree, for reading XMP, IPTC-IIM and EXIF apart and
/// for writes that must leave each container consistent. Built from an ImageIO image whose only
/// metadata was EXIF `Make` `SPFKTestFixture`:
///
///     exiftool -EXIF:ImageDescription="EXIF Description" -EXIF:Artist="EXIF Artist" \
///       -EXIF:Copyright="EXIF Copyright" -EXIF:XPTitle="EXIF Title" -EXIF:XPKeywords="exif1;exif2" \
///       -IPTC:ObjectName="IIM Title" -IPTC:Caption-Abstract="IIM Description" \
///       -IPTC:By-line="IIM Byline" -IPTC:Keywords=iim1 -IPTC:Keywords=iim2 \
///       -IPTC:City="IIM City" -IPTC:CopyrightNotice="IIM Copyright" <file>
///     exiftool "-xmp<=packet.xmp" <file>
///
/// `packet.xmp` holds `dc:title` "XMP Title", `dc:description` "XMP Description", `dc:creator`
/// "XMP Creator", `dc:subject` xmp1 and xmp2, `photoshop:City` "XMP City", and three properties a
/// re-serialization can lose: `crs:Exposure2012` "+0.50", an empty `crd:LookName`, and
/// `Note` "Kept as written" in the namespace `http://ns.spongefork.com/fixture/1.0/`.
///
/// The HEIC has no IIM (the format has nowhere to hold one), so it was written without the `-IPTC`
/// arguments. None holds `dc:rights`.
extension TestBundleResources {
    public var containers_drift_jpg: URL {
        internalResources.resource(named: "containers-drift.jpg")
    }

    public var containers_drift_tif: URL {
        internalResources.resource(named: "containers-drift.tif")
    }

    public var containers_drift_heic: URL {
        internalResources.resource(named: "containers-drift.heic")
    }

    /// ``containers_drift_tif`` under a `.dng` extension: a TIFF the XMP toolkit opens with its
    /// TIFF handler, as it does a real DNG, without a camera file's size.
    public var containers_drift_dng: URL {
        internalResources.resource(named: "containers-drift.dng")
    }

    /// A 64 x 48 HEIC with an HDR gain map whose XMP item comes before the primary image's: the
    /// gain map's holds `HDRGainMap:HDRGainMapVersion` and `HDRGainMapHeadroom`, the primary's
    /// `dc:title` "Primary". ImageIO wrote ``heif_gainmap_xmp_only`` again with that title, through
    /// `CGImageDestinationCopyImageSource`.
    public var heif_gainmap_xmp: URL {
        internalResources.resource(named: "heif-gainmap-xmp.heic")
    }

    /// A HEIC whose only XMP item is its gain map's: ImageIO wrote the image with no metadata and
    /// the gain map with `CGImageDestinationAddAuxiliaryDataInfo`.
    public var heif_gainmap_xmp_only: URL {
        internalResources.resource(named: "heif-gainmap-xmp-only.heic")
    }
}
