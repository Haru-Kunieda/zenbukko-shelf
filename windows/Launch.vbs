Set sh=CreateObject("WScript.Shell")
Set fs=CreateObject("Scripting.FileSystemObject")
root=fs.GetParentFolderName(WScript.ScriptFullName)
node=root & "\tools\node\node.exe"
If Not fs.FileExists(node) Then node="C:\Program Files\nodejs\node.exe"
If Not fs.FileExists(node) Then
 MsgBox "Please run Setup first.", 48, "Zenbukko Shelf"
Else
 sh.Run Chr(34) & node & Chr(34) & " " & Chr(34) & root & "\server.cjs" & Chr(34) & " --launch", 0, False
End If
