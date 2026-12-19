#ifndef UXB_MIR_RATIONAL_SERVICE
#define UXB_MIR_RATIONAL_SERVICE
' Stable IDs shared by the native and WASM hosts.
#define UXB_RAT(sym, idx, spelling) Const UXB_RAT_##sym As Integer = idx
#include "mir_rational_catalog.bi"
#undef UXB_RAT
Private Function UXBMIRRationalService(ByRef target As String) As Integer
    Select Case target
    #define UXB_RAT(sym, idx, spelling) Case spelling: Return idx
    #include "mir_rational_catalog.bi"
    #undef UXB_RAT
    End Select
    Return 0
End Function
#endif
