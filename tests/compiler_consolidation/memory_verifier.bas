Type ParseState As ParserStateForward
#include once "src/semantic/mir_model.fbs"
#include once "src/semantic/mir_verifier.fbs"
Dim model As MIRModule, diagnostic As String
ReDim model.functions(0)
model.functionCount = 1
model.functions(0).name = "MAIN"
Dim fn As MIRFunction Ptr = @model.functions(0)
ReDim fn->blocks(0)
model.functions(0).blockCount = 1
Dim blk As MIRBasicBlock Ptr = @fn->blocks(0)
ReDim blk->instructions(0)
model.functions(0).blocks(0).instructionCount = 1
With model.functions(0).blocks(0).instructions(0)
    .opcodeId = UXB_OPID_MIR_MEMORY_LOAD
    .operandCount = 3
    .operands(0) = "VIRTUAL"
    .operands(1) = "0"
    .operands(2) = "8"
    If UXBMIRStep4VerifyMemory(model, diagnostic) = 0 Then End 142
    .operands(0) = "UNKNOWN"
    If UXBMIRStep4VerifyMemory(model, diagnostic) <> 0 Then End 143
    .operands(0) = "AUTO"
    .operands(2) = "3"
    If UXBMIRStep4VerifyMemory(model, diagnostic) <> 0 Then End 144
    .opcode = "MIR_MEMORY_STORE"
    .operandCount = 4
    .operands(3) = "4bad"
    Dim report As UXBMIRVerifyResult
    If UXBMIRVerifyModule(model, report, diagnostic) = 0 Then End 145
    If report.ok OrElse InStr(report.errorsText, "invalid store width") = 0 Then End 146
    .operands(3) = "4"
    If UXBMIRStep4VerifyMemory(model, diagnostic) = 0 Then End 147
    If UXBMIRVerifyModule(model, report, diagnostic) = 0 Then End 148
    If report.ok = 0 Then Print report.errorsText: End 149
End With
Print "PASS memory verifier"
