import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { util } from '@kit.ArkTS';
import { AppLogger } from '../core/AppLogger';
import { asJsonMap, readNumber, readString, resolveDiscourseUrl } from '../core/DiscourseParsers';
import { UploadedImageAsset } from '../model/DiscourseModels';
import { AppPreferences } from './AppPreferences';
import { WebApiBridge } from './WebApiBridge';

export function buildDiscourseImageMarkdown(
  originalFilename: string,
  width: number,
  height: number,
  shortUrl: string,
  fullUrl: string
): string {
  const cleanName = (originalFilename || 'image').replace(/[\[\]|]/g, '').replace(/\.[^.]+$/, '') || 'image';
  const target = shortUrl.trim().length > 0 ? shortUrl.trim() : fullUrl.trim();
  if (width > 0 && height > 0) {
    // Discourse auto-scales display dimensions to max width 690
    const scale = width > 690 ? 690 / width : 1;
    const dispW = Math.max(1, Math.round(width * scale));
    const dispH = Math.max(1, Math.round(height * scale));
    return `![${cleanName}|${dispW}x${dispH}](${target})`;
  }
  return `![${cleanName}](${target})`;
}

export class ImageUploadService {
  public static async pickAndUploadImages(maxCount: number = 4): Promise<UploadedImageAsset[]> {
    const picker = new photoAccessHelper.PhotoViewPicker();
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = Math.max(1, Math.min(6, maxCount));

    const selectResult = await picker.select(options);
    const uris = selectResult && selectResult.photoUris ? selectResult.photoUris : [];
    if (uris.length === 0) {
      return [];
    }

    const uploaded: UploadedImageAsset[] = [];
    for (let i = 0; i < uris.length; i++) {
      const asset = await ImageUploadService.uploadSingleUri(uris[i], i);
      uploaded.push(asset);
    }
    return uploaded;
  }

  private static async uploadSingleUri(uri: string, idx: number): Promise<UploadedImageAsset> {
    const file: fs.File = await fs.open(uri, fs.OpenMode.READ_ONLY);
    let encodedBase64 = '';
    let filename = `uscf_${Date.now()}_${idx}.jpg`;
    let mimeType = 'image/jpeg';

    try {
      const imageSource = image.createImageSource(file.fd);
      try {
        const info = await imageSource.getImageInfo();
        const origW = info.size.width;
        const origH = info.size.height;
        const qualityPref = AppPreferences.getUploadQuality();
        const maxSide = qualityPref === 'saver' ? 960 : (qualityPref === 'standard' ? 1280 : 1920);
        const jpegQuality = qualityPref === 'saver' ? 72 : (qualityPref === 'standard' ? 80 : 86);
        let targetW = origW;
        let targetH = origH;
        if (origW > maxSide || origH > maxSide) {
          if (origW >= origH) {
            targetW = maxSide;
            targetH = Math.max(1, Math.round((origH * maxSide) / origW));
          } else {
            targetH = maxSide;
            targetW = Math.max(1, Math.round((origW * maxSide) / origH));
          }
        }
        const decodingOpts: image.DecodingOptions = {
          desiredSize: { width: targetW, height: targetH }
        };
        const pixelMap = await imageSource.createPixelMap(decodingOpts);
        try {
          const packer = image.createImagePacker();
          try {
            const packOpts: image.PackingOption = { format: 'image/jpeg', quality: jpegQuality };
            const arrayBuf = await packer.packToData(pixelMap, packOpts);
            const helper = new util.Base64Helper();
            encodedBase64 = await helper.encodeToString(new Uint8Array(arrayBuf));
          } finally {
            packer.release();
          }
        } finally {
          pixelMap.release();
        }
      } finally {
        imageSource.release();
      }
    } catch (imgErr) {
      AppLogger.warn(`Image transcode fallback to raw bytes: ${String(imgErr)}`);
      const stat: fs.Stat = await fs.stat(file.fd);
      const size = Math.min(stat.size, 8 * 1024 * 1024);
      const buf = new ArrayBuffer(size);
      await fs.read(file.fd, buf);
      const helper = new util.Base64Helper();
      encodedBase64 = await helper.encodeToString(new Uint8Array(buf));
      const lowerUri = uri.toLowerCase();
      if (lowerUri.endsWith('.png')) {
        mimeType = 'image/png';
        filename = `uscf_${Date.now()}_${idx}.png`;
      } else if (lowerUri.endsWith('.webp')) {
        mimeType = 'image/webp';
        filename = `uscf_${Date.now()}_${idx}.webp`;
      } else if (lowerUri.endsWith('.gif')) {
        mimeType = 'image/gif';
        filename = `uscf_${Date.now()}_${idx}.gif`;
      }
    } finally {
      try {
        await fs.close(file);
      } catch (_) {
        // Ignore close error
      }
    }

    const res = await WebApiBridge.getInstance().uploadComposerImage(filename, mimeType, encodedBase64);
    if (!res.ok) {
      let msg = res.errorMessage || `图片上传失败 (HTTP ${res.status})`;
      if (res.body.trim().length > 0) {
        try {
          const errMap = asJsonMap(JSON.parse(res.body) as Object);
          const errs = errMap ? errMap['errors'] : undefined;
          if (Array.isArray(errs) && errs.length > 0) {
            msg = String(errs[0]);
          }
        } catch (_) {
          // Keep default error
        }
      }
      throw new Error(msg);
    }

    const map = asJsonMap(JSON.parse(res.body) as Object);
    const shortUrl = readString(map, 'short_url');
    const url = resolveDiscourseUrl(readString(map, 'url'));
    const origName = readString(map, 'original_filename', filename);
    const width = readNumber(map, 'width', 0);
    const height = readNumber(map, 'height', 0);
    const id = readNumber(map, 'id', 0);
    const markdown = buildDiscourseImageMarkdown(origName, width, height, shortUrl, url);

    return {
      id: id,
      url: url,
      shortUrl: shortUrl,
      originalFilename: origName,
      width: width,
      height: height,
      markdown: markdown,
      previewSrc: `data:${mimeType};base64,${encodedBase64}`
    };
  }
}
