unit RunAuditService;

interface

uses
    Core.Entities.RunAudit,
    Core.Interfaces.Data,
    Core.Interfaces.Services,
    SecurityScanner,
    System.SysUtils
    ;

type
    TRunAuditService = class(TInterfacedObject, IRunAuditService)
    public
        const
            // Пределы, чтобы одна команда не раздувала строку аудита
            MAX_SNAPSHOT_LENGTH = 4000;
            MAX_TITLE_LENGTH = 512;
    private
        FRepository: IRunAuditRepository;
        FScanner: ISecurityScanner;
        class function RedactText(const Text: string; Scanner: ISecurityScanner;
            MaxLength: Integer): string; static;
    public
        constructor Create(Repository: IRunAuditRepository; Scanner: ISecurityScanner);
        function BeginRun(const Start: TRunAuditStart): Int64;
        procedure FinishRun(RunID: Int64; const Finish: TRunAuditFinish);
        function Query(const Filter: TRunAuditFilter): TArray<TRunAuditRecord>;
        // Публичная обёртка для тестов redaction
        class function Redact(const Text: string; Scanner: ISecurityScanner): string; static;
    end;

implementation

uses
    System.Math
    ;

constructor TRunAuditService.Create(Repository: IRunAuditRepository;
    Scanner: ISecurityScanner);
begin
    inherited Create;
    FRepository := Repository;
    FScanner := Scanner;
end;

class function TRunAuditService.RedactText(const Text: string;
    Scanner: ISecurityScanner; MaxLength: Integer): string;
var
    Ranges: TArray<TSecretRange>;
    Masked: TArray<Boolean>;
    Builder: TStringBuilder;
    I, J, StartPos, EndPos: Integer;
begin
    Result := Text;
    if Text = '' then
        Exit;

    if not Assigned(Scanner) then
        Exit('***');

    begin
        try
            Ranges := Scanner.FindSensitiveRanges(Text);
        except
            // Fail-closed: если сканер не смог проверить текст,
            // в аудит уходит маска, а не потенциальный секрет
            Ranges := nil;
            Result := '***';
            Exit;
        end;

        if Length(Ranges) > 0 then
        begin
            SetLength(Masked, Length(Text) + 1);
            for I := 0 to High(Ranges) do
            begin
                StartPos := Max(1, Ranges[I].StartOffset + 1);
                EndPos := Min(Length(Text), Ranges[I].StartOffset + Ranges[I].Length);
                for J := StartPos to EndPos do
                    Masked[J] := True;
            end;

            Builder := TStringBuilder.Create(Length(Text));
            try
                I := 1;
                while I <= Length(Text) do
                begin
                    if Masked[I] then
                    begin
                        while (I <= Length(Text)) and Masked[I] do
                            Inc(I);
                        Builder.Append('***');
                    end
                    else
                    begin
                        Builder.Append(Text[I]);
                        Inc(I);
                    end;
                end;
                Result := Builder.ToString;
            finally
                Builder.Free;
            end;
        end;
    end;

    if (MaxLength > 0) and (Length(Result) > MaxLength) then
        Result := Copy(Result, 1, MaxLength) + '...';
end;

class function TRunAuditService.Redact(const Text: string;
    Scanner: ISecurityScanner): string;
begin
    Result := RedactText(Text, Scanner, MAX_SNAPSHOT_LENGTH);
end;

function TRunAuditService.BeginRun(const Start: TRunAuditStart): Int64;
var
    Sanitized: TRunAuditStart;
begin
    Sanitized := Start;
    Sanitized.CommandSnapshot := RedactText(Start.CommandSnapshot, FScanner,
        MAX_SNAPSHOT_LENGTH);
    Sanitized.TargetWindowTitle := RedactText(Start.TargetWindowTitle, FScanner,
        MAX_TITLE_LENGTH);
    Result := FRepository.BeginRun(Sanitized);
end;

procedure TRunAuditService.FinishRun(RunID: Int64; const Finish: TRunAuditFinish);
var
    Value: TRunAuditFinish;
begin
    Value := Finish;
    if Value.DurationMs < 0 then
        Value.DurationMs := 0;
    if Value.Error <> '' then
        Value.Error := RunStatusToText(Value.Status);
    FRepository.FinishRun(RunID, Value);
end;

function TRunAuditService.Query(const Filter: TRunAuditFilter): TArray<TRunAuditRecord>;
begin
    Result := FRepository.Query(Filter);
end;

end.
