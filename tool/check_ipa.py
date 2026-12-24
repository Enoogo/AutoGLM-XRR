"""Check an unsigned iPhone release before uploading."""
import hashlib
import plistlib
import sys
import zipfile
from pathlib import Path

ipa = Path(sys.argv[1])
root = "Payload/Runner.app/"
with zipfile.ZipFile(ipa) as archive:
    names = set(archive.namelist())
    assert archive.testzip() is None
    assert all(n.startswith("Payload/") and ".." not in Path(n).parts for n in names)
    assert not any(n.endswith((".mobileprovision", ".p12", ".jks", ".keystore", ".env")) for n in names)
    assert root + "Frameworks/App.framework/App" in names
    assert root + "Frameworks/Flutter.framework/Flutter" in names
    metadata = archive.read(root + "Metadata.appintents/extract.actionsdata")
    for action in (b"AskXRR",b"InterruptIntent",b"ReadingIntent",b"AnswerCard",b"ChangePage"):
        assert action in metadata, action
    assert archive.getinfo(root + "Runner").external_attr >> 16 & 0o111
    for ext in ["", "AskShare", "StatusWidget"]:
        base = root + ("PlugIns/" + ext + ".appex/" if ext else "")
        data = plistlib.loads(archive.read(base + "Info.plist"))
        assert data["CFBundleIdentifier"] == "com.enoogo.xrr" + ("." + ext if ext else "")
        assert data["CFBundleShortVersionString"] == "0.1.19" and data["CFBundleVersion"] == "20"
        binary = archive.read(base + data["CFBundleExecutable"])
        assert binary[:4] == b"\xcf\xfa\xed\xfe" and binary[4:8] == b"\x0c\x00\x00\x01", "Expected arm64"
        assert data["XRRAppGroup"] == "group.com.enoogo.xrr"
        assert data["MinimumOSVersion"].startswith("26.")
        if not ext:
            assert data["NSSupportsLiveActivities"] and "audio" in data["UIBackgroundModes"]
        else:
            assert data["NSExtension"]["NSExtensionPointIdentifier"] == (
                "com.apple.share-services" if ext == "AskShare" else "com.apple.widgetkit-extension")
        print(data["CFBundleIdentifier"], len(binary), "bytes")
print(hashlib.sha256(ipa.read_bytes()).hexdigest(), ipa.name)
