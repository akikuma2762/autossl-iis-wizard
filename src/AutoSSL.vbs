Option Explicit
' AutoSSL for IIS - windowless elevated launcher.
' Launches the WPF wizard via PowerShell with the console hidden and admin
' elevation (UAC), so no cmd/console window ever appears - only the GUI.
Dim fso, here, wiz, extra, i, sh
Set fso = CreateObject("Scripting.FileSystemObject")
here = fso.GetParentFolderName(WScript.ScriptFullName)
wiz = here & "\AutoSSL.Wizard.ps1"
extra = ""
For i = 0 To WScript.Arguments.Count - 1
  extra = extra & " " & WScript.Arguments(i)
Next
Set sh = CreateObject("Shell.Application")
sh.ShellExecute "powershell.exe", _
  "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & wiz & """" & extra, _
  "", "runas", 0
