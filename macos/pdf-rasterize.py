"""Render the pdftoppm subset used by the local Zenbukko OCR pipeline."""
import sys
from pathlib import Path
import pypdfium2 as pdfium

def main(args):
    if args in (["-v"], ["--version"]):
        print("Zenbukko PDF rasterizer (PDFium)")
        return
    if len(args) != 5 or args[0] != "-r" or args[2] != "-png":
        raise SystemExit("Usage: pdftoppm -r DPI -png INPUT.pdf OUTPUT_PREFIX")
    dpi = int(args[1])
    if not 36 <= dpi <= 600:
        raise SystemExit("DPI must be 36–600")
    prefix = Path(args[4])
    doc = pdfium.PdfDocument(args[3])
    try:
        if not len(doc):
            raise SystemExit("Empty PDF")
        width = len(str(len(doc)))
        for i in range(len(doc)):
            page = doc[i]
            try:
                w, h = page.get_size()
                if (w * dpi / 72) * (h * dpi / 72) > 60_000_000:
                    raise SystemExit("PDF page is too large to render safely")
                bitmap = page.render(scale=dpi / 72)
                try:
                    bitmap.to_pil().save(f"{prefix}-{i+1:0{width}d}.png", "PNG")
                finally:
                    bitmap.close()
            finally:
                page.close()
    finally:
        doc.close()

if __name__ == "__main__":
    main(sys.argv[1:])
