' IMPORT "module" AS alias selects the public header in include/modules.
' Keep the legacy bare-name and foreign-language IMPORT paths separate.
Private Function LexerModuleIdent(ByRef raw As String, ByRef posn As Integer) As String
    Dim first As Integer = posn
    If LexerIsIdentStartChar(Mid(raw, posn, 1)) = 0 Then Return ""
    posn += 1
    Do While posn <= Len(raw) AndAlso LexerIsIdentPartChar(Mid(raw, posn, 1))
        posn += 1
    Loop
    Return Mid(raw, first, posn-first)
End Function

Private Sub LexerModuleSpace(ByRef raw As String, ByRef posn As Integer)
    Do While posn <= Len(raw) AndAlso (raw[posn-1] = 32 OrElse raw[posn-1] = 9)
        posn += 1
    Loop
End Sub

Private Function LexerQuotedModule(ByVal raw As String, ByRef header As String, ByRef scopeName As String) As Integer
    Dim p As Integer = 1
    LexerModuleSpace raw, p
    If Mid(raw, p, 1) <> Chr(34) Then Return 0
    p += 1
    Dim moduleName As String = LexerModuleIdent(raw, p)
    If moduleName = "" OrElse Mid(raw, p, 1) <> Chr(34) Then Return -1
    p += 1
    LexerModuleSpace raw, p
    If UCase(LexerModuleIdent(raw, p)) <> "AS" Then Return -1
    LexerModuleSpace raw, p
    scopeName = LexerModuleIdent(raw, p)
    If scopeName = "" Then Return -1
    LexerModuleSpace raw, p
    If p <= Len(raw) AndAlso raw[p-1] <> 39 Then Return -1
    header = Chr(34) & "include/modules/" & LCase(moduleName) & ".uxbh" & Chr(34)
    Return 1
End Function
