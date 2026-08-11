[Setup]
AppName=AutoSSL for IIS — 憑證自動更新精靈
AppVersion=1.0.1
DefaultDirName={autopf}\AutoSSL-IIS
DefaultGroupName=AutoSSL for IIS
DisableProgramGroupPage=yes
OutputDir=Output
OutputBaseFilename=AutoSSL-Setup
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin

[Files]
Source: "..\src\*";    DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "..\engine\*"; DestDir: "{app}\engine"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\AutoSSL for IIS 精靈"; Filename: "{sys}\wscript.exe"; Parameters: """{app}\AutoSSL.vbs"""; WorkingDir: "{app}"
Name: "{group}\解除安裝";           Filename: "{uninstallexe}"

[Run]
Filename: "{sys}\wscript.exe"; Parameters: """{app}\AutoSSL.vbs"""; Description: "立即執行 AutoSSL 精靈"; Flags: postinstall skipifsilent nowait
