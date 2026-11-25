Set WshShell = CreateObject("WScript.Shell")
WshShell.CurrentDirectory = "E:\findy"
WshShell.Run "C:\Users\youmi\AppData\Local\Programs\Python\Python311\pythonw.exe scripts\keep_alive_24h.py", 0, False

