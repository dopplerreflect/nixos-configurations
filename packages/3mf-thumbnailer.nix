
{ pkgs, ... }:

let

  threemf-thumbnailer = pkgs.symlinkJoin {
    name = "3mf-thumbnailer";
    paths = [
      (pkgs.writeShellApplication {
        name = "3mf-thumbnailer";
        runtimeInputs = [ pkgs.python3 pkgs.f3d ];
        text = ''
          in_file="$1"
          out_file="$2"


          if python3 - "$in_file" "$out_file" <<'EOF'
          import sys, zipfile, xml.etree.ElementTree as ET

          in_path, out_path = sys.argv[1], sys.argv[2]
          try:
              with zipfile.ZipFile(in_path, "r") as zf:
                  names = zf.namelist()
                  name_set = set(names)
                  target = None

                  # 1. Check all .rels files (root and 3D/_rels/) for thumbnail relationships
                  for rel_file in [n for n in names if n.endswith(".rels")]:
                      root = ET.fromstring(zf.read(rel_file))
                      for rel in root:
                          if "thumbnail" in rel.attrib.get("Type", "").lower():
                              cand = rel.attrib.get("Target", "").lstrip("/")
                              if cand in name_set:
                                  target = cand
                                  break
                      if target:
                          break

                  # 2. Check common slicer preview paths (Bambu, Orca, Prusa, MakerWorld)
                  if not target:
                      preferred = (
                          "Metadata/thumbnail.png",
                          "Metadata/plate_1.png",
                          "Metadata/top_1.png",
                          "Metadata/pick_1.png",
                      )
                      for fallback in preferred:
                          if fallback in name_set:
                              target = fallback
                              break

                  # 3. Fallback to any PNG/JPG inside Metadata/ or .thumbnails/
                  if not target:
                      imgs = sorted(
                          n for n in names
                          if n.lower().endswith((".png", ".jpg", ".jpeg"))
                          and ("metadata/" in n.lower() or "thumbnail" in n.lower() or "plate" in n.lower())
                      )
                      if imgs:
                          target = imgs[0]

                  if target:
                      with open(out_path, "wb") as f:
                          f.write(zf.read(target))
                      sys.exit(0)
          except Exception:
              pass
          sys.exit(1)
          EOF
          
          then
            exit 0
          fi


          exec f3d "$in_file" \
            --no-cache \
            --resolution="512,512" \
            --output="$out_file"
        '';
      })

      (pkgs.writeTextDir "share/thumbnailers/z-3mf.thumbnailer" ''
        [Thumbnailer Entry]
        TryExec=3mf-thumbnailer
        Exec=3mf-thumbnailer %i %o %s
        MimeType=model/3mf;application/vnd.ms-package.3dmanufacturing-3dmodel+xml;application/vnd.ms-3mfdocument;
      '')

      (pkgs.writeTextDir "share/mime/packages/3mf.xml" ''
        <?xml version="1.0" encoding="UTF-8"?>
        <mime-info xmlns="http://freedesktop.org">
          <mime-type type="model/3mf">
            <comment>3D Manufacturing Format</comment>
            <glob pattern="*.3mf"/>
          </mime-type>
        </mime-info>
      '')
    ];
  };
in
{
  environment.systemPackages = [
    pkgs.f3d
    threemf-thumbnailer
  ];

  # Exposes thumbnailers and MIME types to Nautilus's sandbox (per the NixOS Wiki)
  environment.pathsToLink = [
    "/share/thumbnailers"
    "/share/mime"
  ];
}
