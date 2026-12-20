//! Custom item icons.
//!
//! Uploaded PNG, JPEG, or WebP bytes are decoded, cropped to a square,
//! scaled to at most 128×128, and re-encoded as PNG. The thumbnail stays
//! inside the encrypted vault body. Invalid or oversized input is rejected.

use std::io::Cursor;

use image::imageops::FilterType;
use image::{DynamicImage, GenericImageView, ImageFormat, ImageReader};

use super::error::Error;

pub(crate) const MAX_UPLOAD_BYTES: usize = 2 * 1024 * 1024;
pub(crate) const MAX_ICON_BYTES: usize = 64 * 1024;
pub(crate) const ICON_EDGE: u32 = 128;

pub(crate) fn normalize_custom_icon(bytes: &[u8]) -> Result<Vec<u8>, Error> {
    if bytes.is_empty() || bytes.len() > MAX_UPLOAD_BYTES {
        return Err(Error::InvalidInput);
    }
    let format = sniff(bytes).ok_or(Error::InvalidInput)?;
    let reader = ImageReader::with_format(Cursor::new(bytes), format);
    let image = reader.decode().map_err(|_| Error::InvalidInput)?;
    let square = crop_square(image);
    let resized = if square.width() > ICON_EDGE || square.height() > ICON_EDGE {
        square.resize_exact(ICON_EDGE, ICON_EDGE, FilterType::Triangle)
    } else {
        square
    };
    let mut encoded = Vec::new();
    resized
        .write_to(&mut Cursor::new(&mut encoded), ImageFormat::Png)
        .map_err(|_| Error::InvalidInput)?;
    if encoded.is_empty() || encoded.len() > MAX_ICON_BYTES {
        return Err(Error::TooLarge);
    }
    Ok(encoded)
}

fn sniff(bytes: &[u8]) -> Option<ImageFormat> {
    if bytes.starts_with(&[0x89, b'P', b'N', b'G', 0x0D, 0x0A, 0x1A, 0x0A]) {
        Some(ImageFormat::Png)
    } else if bytes.len() >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF {
        Some(ImageFormat::Jpeg)
    } else if bytes.len() >= 12 && &bytes[0..4] == b"RIFF" && &bytes[8..12] == b"WEBP" {
        Some(ImageFormat::WebP)
    } else {
        None
    }
}

fn crop_square(image: DynamicImage) -> DynamicImage {
    let (width, height) = image.dimensions();
    if width == 0 || height == 0 {
        return image;
    }
    let edge = width.min(height);
    let x = (width - edge) / 2;
    let y = (height - edge) / 2;
    image.crop_imm(x, y, edge, edge)
}

#[cfg(test)]
mod tests {
    use super::*;
    use image::{ImageBuffer, Rgba};

    fn png_bytes(width: u32, height: u32) -> Vec<u8> {
        let img: ImageBuffer<Rgba<u8>, Vec<u8>> =
            ImageBuffer::from_pixel(width, height, Rgba([20, 80, 160, 255]));
        let mut out = Vec::new();
        DynamicImage::ImageRgba8(img)
            .write_to(&mut Cursor::new(&mut out), ImageFormat::Png)
            .unwrap();
        out
    }

    #[test]
    fn thumbnail_is_square_png_within_the_size_cap() {
        let encoded = normalize_custom_icon(&png_bytes(400, 240)).unwrap();
        assert!(encoded.len() <= MAX_ICON_BYTES);
        assert!(encoded.starts_with(&[0x89, b'P', b'N', b'G']));
        let decoded = image::load_from_memory(&encoded).unwrap();
        assert_eq!(decoded.width(), ICON_EDGE);
        assert_eq!(decoded.height(), ICON_EDGE);
    }

    #[test]
    fn invalid_and_oversized_inputs_are_rejected() {
        assert_eq!(
            normalize_custom_icon(b"not-an-image").unwrap_err(),
            Error::InvalidInput
        );
        assert_eq!(
            normalize_custom_icon(&vec![0u8; MAX_UPLOAD_BYTES + 1]).unwrap_err(),
            Error::InvalidInput
        );
        let jpeg = {
            let img: ImageBuffer<Rgba<u8>, Vec<u8>> =
                ImageBuffer::from_pixel(32, 32, Rgba([200, 40, 40, 255]));
            let mut out = Vec::new();
            DynamicImage::ImageRgba8(img)
                .write_to(&mut Cursor::new(&mut out), ImageFormat::Jpeg)
                .unwrap();
            out
        };
        let encoded = normalize_custom_icon(&jpeg).unwrap();
        assert!(encoded.starts_with(&[0x89, b'P', b'N', b'G']));
    }
}
