@echo off
Title INILOG - Central de Impressao
color 0B
mode 80,18
ren Created by Francisney Delmondes
ren francisney@inilgog.com.br
ren www.inilog.com
rem @francisneydelmondes @inilog #inilog #francisneydelmondes

cls 

echo ========================================================
echo   INILOG  ^|  CENTRAL DE IMPRESSAO
echo ========================================================
echo.
echo   ATENCAO: Execute com a impressora desligada!
echo   [1/3] Parando o servico de impressao...
net stop spooler
echo   [2/3] Limpando fila de impressao...
del /q/f/s %systemroot%\system32\spool\PRINTERS\*.*
echo   [3/3] Reiniciando o servico...
net start spooler

mshta vbscript:Execute("msgbox ""Comando realizado! Pode ligar a impressora e realizar os testes. https://inilog.com/hesk "":close")
cls
exit
