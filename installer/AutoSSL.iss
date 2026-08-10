[Setup]
AppName=AutoSSL for IIS — 憑證自動更新精靈
AppVersion=1.0.0
DefaultDirName={autopf}\AutoSSL-IIS
DefaultGroupName=AutoSSL for IIS
DisableProgramGroupPage=yes
OutputDir=Output
OutputBaseFilename=AutoSSL-Setup
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64
PrivilegesRequired=admin
RequestExecutionLevel=admin

[Files]
Source: "..\src\*";    DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "..\engine\*"; DestDir: "{app}\engine"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\AutoSSL for IIS 精靈"; Filename: "{app}\AutoSSL.cmd"; WorkingDir: "{app}"
Name: "{group}\解除安裝";           Filename: "{uninstallexe}"

[Run]
Filename: "{app}\AutoSSL.cmd"; Description: "立即執行 AutoSSL 精靈"; Flags: postinstall skipifsilent nowait
