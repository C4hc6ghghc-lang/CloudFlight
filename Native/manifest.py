from pathlib import Path
import sys, plistlib
app=Path(sys.argv[1])
ex=sys.argv[2]
bundle=plistlib.loads((app/'Info.plist').read_bytes())
for key in ['CFBundleIcons','UIApplicationSceneManifest','UISupportedInterfaceOrientations','UIBackgroundModes','UILaunchScreen','NSSupportsLiveActivities','CADisableMinimumFrameDurationOnPhone','LSRequiresIPhoneOS']:
    bundle.pop(key,None)
bundle.update(CFBundleExecutable=ex,CFBundleName=ex,CFBundleDisplayName='云航实时航班' if ex=='CloudIsland' else '云航专注屏蔽',
              CFBundleIdentifier=bundle['CFBundleIdentifier']+'.'+ex,CFBundlePackageType='XPC!')
if ex=='CloudIsland':
    bundle['MinimumOSVersion']='16.2'
    bundle['NSExtension']={'NSExtensionPointIdentifier':'com.apple.widgetkit-extension'}
else:
    bundle['NSExtension']={'NSExtensionPointIdentifier':'com.apple.deviceactivity.monitor-extension','NSExtensionPrincipalClass':'CloudShield.Monitor'}
(app/'PlugIns'/(ex+'.appex')/'Info.plist').write_bytes(plistlib.dumps(bundle))
