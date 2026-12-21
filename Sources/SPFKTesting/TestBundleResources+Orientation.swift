// Copyright Ryan Francesconi. All Rights Reserved. Revision History at https://github.com/ryanfrancesconi/spfk-testing

import Foundation

// MARK: - Orientation

/// Two seconds of ffmpeg's `testsrc2` at 160×120, 24 fps, with a sine on an AAC track:
///
///     ffmpeg -f lavfi -i testsrc2=size=160x120:rate=24:duration=2 -f lavfi -i sine=duration=2 \
///       -c:v libx264 -pix_fmt yuv420p -c:a aac -shortest orientation-pattern.mov
///
/// The MP4 is the MOV remuxed with `-c copy`. The picture is asymmetric under every rotation and
/// mirror, so an orientation test can tell all 8 apart; ``sample_mov`` is nearly uniform gray and
/// cannot.
extension TestBundleResources {
    public var orientation_pattern_mov: URL {
        internalResources.resource(named: "orientation-pattern.mov")
    }

    public var orientation_pattern_mp4: URL {
        internalResources.resource(named: "orientation-pattern.mp4")
    }
}

/// `songbird` at 400×226, stored unrotated with `irot 1`, which ImageIO reads as orientation 8:
///
///     ffmpeg -i songbird.jpg -vf scale=400:-2 small.png
///     avifenc -q 70 --irot 1 small.png orientation-8.avif
///
/// ImageIO reads an AVIF's orientation but cannot write one, so this is the only way to get a
/// rotated AVIF.
extension TestBundleResources {
    public var orientation_8_avif: URL {
        internalResources.resource(named: "orientation-8.avif")
    }
}

// MARK: - Video re-encoding

/// One second of `testsrc2` at 640×360, 24 fps, HEVC 10-bit HLG in BT.2020, with luma peaking above
/// HLG's SDR reference white:
///
///     ffmpeg -f lavfi -i testsrc2=size=640x360:rate=24:duration=1 -vf format=yuv420p10le -c:v libx265 \
///       -x265-params "colorprim=bt2020:transfer=arib-std-b67:colormatrix=bt2020nc" -tag:v hvc1 \
///       -color_primaries bt2020 -color_trc arib-std-b67 -colorspace bt2020nc hlg-pattern.mov
///
/// The Matroska file is its first six frames, with the color stated in the container:
///
///     ffmpeg -i hlg-pattern.mov -frames:v 6 -c copy hlg-pattern.mkv
///
/// Six frames of the same pattern at 160×120 in ProRes 422:
///
///     ffmpeg -f lavfi -i testsrc2=size=160x120:rate=24:duration=0.25 -c:v prores_ks -profile:v 2 \
///       -pix_fmt yuv422p10le prores-pattern.mov
extension TestBundleResources {
    public var hlg_pattern_mov: URL {
        internalResources.resource(named: "hlg-pattern.mov")
    }

    public var hlg_pattern_mkv: URL {
        internalResources.resource(named: "hlg-pattern.mkv")
    }

    public var prores_pattern_mov: URL {
        internalResources.resource(named: "prores-pattern.mov")
    }
}
