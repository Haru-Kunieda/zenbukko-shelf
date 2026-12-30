Set sh=CreateObject("WScript.Shell")
Set fs=CreateObject("Scripting.FileSystemObject")
root=fs.GetParentFolderName(WScript.ScriptFullName)
sh.Run Chr(34) & root & "\Login.cmd" & Chr(34), 1, False
