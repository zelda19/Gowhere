"use client";

const maxBytes = 2 * 1024 * 1024;
const maxWidth = 1200;

export async function compressPhoto(file: File): Promise<Blob> {
  const url = URL.createObjectURL(file);
  try {
    const image = new Image();
    image.src = url;
    await image.decode();
    const canvas = document.createElement("canvas");
    const context = canvas.getContext("2d");
    if (!context || typeof canvas.toBlob !== "function") {
      if (file.size <= maxBytes && image.naturalWidth <= maxWidth && /^(image\/jpeg|image\/png|image\/webp)$/.test(file.type)) return file;
      throw new Error("This browser cannot resize that photo. Choose a smaller JPEG, PNG, or WebP.");
    }
    let scale = Math.min(1, maxWidth / Math.max(image.naturalWidth, image.naturalHeight));
    for (const quality of [0.85, 0.72, 0.55, 0.45]) {
      canvas.width = Math.max(1, Math.round(image.naturalWidth * scale));
      canvas.height = Math.max(1, Math.round(image.naturalHeight * scale));
      context.fillStyle = "white";
      context.fillRect(0, 0, canvas.width, canvas.height);
      context.drawImage(image, 0, 0, canvas.width, canvas.height);
      for (const format of ["image/webp", "image/jpeg"]) {
        const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, format, quality));
        if (blob?.type === format && blob.size <= maxBytes) return blob;
      }
      scale *= 0.75;
    }
    throw new Error("Could not compress this photo below 2 MB.");
  } finally {
    URL.revokeObjectURL(url);
  }
}
