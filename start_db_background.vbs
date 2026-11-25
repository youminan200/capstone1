Set WshShell = CreateObject("WScript.Shell")
WshShell.CurrentDirectory = "E:\findy\server"
WshShell.Run "C:\Users\youmi\AppData\Local\Programs\Python\Python311\pythonw.exe server.py", 0, False
