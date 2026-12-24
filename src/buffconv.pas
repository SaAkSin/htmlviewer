{ Converters from the character encodings of HTML files to Unicode.

  The original unit of HtmlViewer has its own tables, which follow the source of libiconv. This
  one is new. It asks the system, over the string manager of Free Pascal, and keeps what it
  learned.

  A character outside of the basic plane, such as an emoji, comes as two characters of UTF-16.
  The original gives a replacement character for it. }
unit BuffConv;

{$I htmlcons.inc}

interface

uses
  SysUtils, HtmlGlobals, HtmlBuffer;

type
  { Gives the second half of a character of UTF-16 in the next call. The last unit of the
    source belongs to it, so that a position in the source is never at the end of a character
    whose second half is still to come. }
  TBuffConvPaired = class(TBuffConverter)
  private
    FLow: TBuffChar;
    FLowPos: PByte;
  protected
    procedure Assign(Source: TBuffConverter); override;
    { Reads one character. Low is only set for a second half. }
    function Decode(out Low: TBuffChar): TBuffChar; virtual; abstract;
    { Goes back by one unit }
    procedure Back;
  public
    function NextChar: TBuffChar; override;
  end;

  TBuffConvUTF8 = class(TBuffConvPaired)
  protected
    function Decode(out Low: TBuffChar): TBuffChar; override;
  end;

  { Any code page of one or more bytes for a character that the system knows }
  TBuffConvCodePage = class(TBuffConvPaired)
  protected
    function Decode(out Low: TBuffChar): TBuffChar; override;
  end;

  { The encodings that change their character set with an escape sequence }
  TBuffConvISO2022 = class(TBuffConverter)
  private
    { The code page of the characters of two bytes, or 0 for one byte }
    FSet: TBuffCodePage;
    { Of the characters after the control character SO }
    FShiftSet: TBuffCodePage;
    FShifted, FKatakana: Boolean;
  protected
    procedure Assign(Source: TBuffConverter); override;
  public
    function NextChar: TBuffChar; override;
  end;

implementation

const
  Unknown = TBuffChar($FFFD);
  CP_EUC_JP = 51932;
  CP_EUC_CN = 51936;
  CP_EUC_KR = 51949;

type
  { What the characters of one or two bytes are. A 0 is not known yet. }
  TPage = class
    CodePage: TBuffCodePage;
    Chars: array[Word] of TBuffChar;
  end;

var
  Pages: array of TPage;
  PagesLock: TRTLCriticalSection;

{ The system does not have all of the numbers. }
function SystemPage(CodePage: TBuffCodePage): TBuffCodePage;
begin
  case CodePage of
    { Browsers read ISO 8859-1 and ASCII as this too. }
    28591, 20127: Result := 1252;
    943: Result := 932;
    20932: Result := CP_EUC_JP;
    936, 20936, CP_EUC_CN: Result := 936;
    20949, CP_EUC_KR: Result := 949;
    51950: Result := 950;
    38598: Result := 28598;
  else
    Result := CodePage;
  end;
end;

function Convert(CodePage: TBuffCodePage; const Bytes: array of Byte; Count: Integer): UnicodeString;
begin
  Result := '';
  widestringmanager.Ansi2UnicodeMoveProc(@Bytes[0], TSystemCodePage(SystemPage(CodePage)),
    Result, Count);
  { The system gives a question mark for what is not in the code page. }
  if (Result = '') or ((Result[1] = '?') and (Bytes[0] <> Ord('?'))) or (Length(Result) > 2) or
    ((Length(Result) = 2) and ((Result[1] < #$D800) or (Result[1] > #$DBFF))) then
    Result := Unknown;
end;

function PageOf(CodePage: TBuffCodePage): TPage;
var
  I: Integer;
begin
  EnterCriticalSection(PagesLock);
  try
    for I := 0 to High(Pages) do
      if Pages[I].CodePage = CodePage then
        Exit(Pages[I]);
    Result := TPage.Create;
    Result.CodePage := CodePage;
    SetLength(Pages, Length(Pages) + 1);
    Pages[High(Pages)] := Result;
  finally
    LeaveCriticalSection(PagesLock);
  end;
end;

function Lookup(CodePage: TBuffCodePage; First, Second: Byte): TBuffChar;
var
  Page: TPage;
  S: UnicodeString;
begin
  Page := PageOf(CodePage);
  Result := Page.Chars[First shl 8 or Second];
  if Result <> #0 then Exit;
  if First = 0 then
    S := Convert(CodePage, [Second], 1)
  else
    S := Convert(CodePage, [First, Second], 2);
  if Length(S) = 1 then
    Result := S[1]
  else
    Result := Unknown;
  Page.Chars[First shl 8 or Second] := Result;
end;

{ TBuffConvPaired }

procedure TBuffConvPaired.Assign(Source: TBuffConverter);
begin
  inherited;
  if Source is TBuffConvPaired then
  begin
    FLow := TBuffConvPaired(Source).FLow;
    FLowPos := TBuffConvPaired(Source).FLowPos;
  end;
end;

procedure TBuffConvPaired.Back;
begin
  if (FInitalCodePage = CP_UTF16LE) or (FInitalCodePage = CP_UTF16BE) then
    Dec(FPos.WordPtr)
  else
    Dec(FPos.BytePtr);
end;

function TBuffConvPaired.NextChar: TBuffChar;
begin
  if (FLow <> #0) and (FPos.BytePtr = FLowPos) then
  begin
    Result := FLow;
    FLow := #0;
    GetNext;
    Exit;
  end;
  Result := Decode(FLow);
  if FLow <> #0 then
  begin
    Back;
    FLowPos := FPos.BytePtr;
  end;
end;

{ TBuffConvUTF8 }

function TBuffConvUTF8.Decode(out Low: TBuffChar): TBuffChar;
var
  Code: LongWord;
  Unit1: Word;
  Count, I: Integer;
begin
  Low := #0;
  Unit1 := GetNext;
  case Unit1 of
    0..$7F: Exit(TBuffChar(Unit1));
    $C2..$DF: begin Count := 1; Code := Unit1 and $1F; end;
    $E0..$EF: begin Count := 2; Code := Unit1 and $0F; end;
    $F0..$F4: begin Count := 3; Code := Unit1 and $07; end;
  else
    { More than a byte: the text was Unicode already. }
    if Unit1 > $FF then
      Exit(TBuffChar(Unit1));
    Exit(Unknown);
  end;
  for I := 1 to Count do
  begin
    if FPos.AnsiChr >= FEnd.AnsiChr then Exit(Unknown);
    Unit1 := GetNext;
    if (Unit1 and $FFC0) <> $80 then
    begin
      Back;
      Exit(Unknown);
    end;
    Code := Code shl 6 or (Unit1 and $3F);
  end;
  if (Count = 2) and (Code < $800) or (Count = 3) and ((Code < $10000) or (Code > $10FFFF)) then
    Exit(Unknown);
  if Code < $10000 then Exit(TBuffChar(Code));
  Dec(Code, $10000);
  Low := TBuffChar($DC00 or (Code and $3FF));
  Result := TBuffChar($D800 or (Code shr 10));
end;

{ TBuffConvCodePage }

{ Whether a byte begins a character of more than one }
function IsLead(CodePage: TBuffCodePage; B: Byte): Boolean;
begin
  case CodePage of
    932, 943: Result := (B in [$81..$9F, $E0..$FC]);
    936, 949, 950, 1361, 20936, 20949, 20932, 51932, 51936, 51949, 51950, 54936:
      Result := (B >= $81) and (B <= $FE);
  else
    Result := False;
  end;
end;

function TBuffConvCodePage.Decode(out Low: TBuffChar): TBuffChar;
var
  Bytes: array[0..3] of Byte;
  Count, Unit1: Integer;
  S: UnicodeString;

  function Next: Boolean;
  begin
    Result := False;
    if FPos.AnsiChr >= FEnd.AnsiChr then Exit;
    Unit1 := GetNext;
    { A second byte is never one of these, so that a broken character does not take the tag
      behind it along. }
    if (Unit1 < $30) or (Unit1 > $FF) then
    begin
      Back;
      Exit;
    end;
    Bytes[Count] := Unit1;
    Inc(Count);
    Result := True;
  end;

begin
  Low := #0;
  Unit1 := GetNext;
  if (Unit1 < $20) or (Unit1 > $FF) then Exit(TBuffChar(Unit1));
  Bytes[0] := Unit1;
  Count := 1;
  if not IsLead(CodePage, Bytes[0]) then Exit(Lookup(CodePage, 0, Bytes[0]));
  if not Next then Exit(Unknown);
  if (CodePage = CP_EUC_JP) and (Bytes[0] = $8F) or
    (CodePage = 54936) and (Bytes[1] <= $39) then
  begin
    if not Next then Exit(Unknown);
    if (CodePage = 54936) and not Next then Exit(Unknown);
    S := Convert(CodePage, Bytes, Count);
    if Length(S) = 2 then
      Low := S[2];
    Exit(S[1]);
  end;
  Result := Lookup(CodePage, Bytes[0], Bytes[1]);
  { Two bytes for a character outside of the basic plane do not occur in what is known here. }
  if (Result = Unknown) and (Bytes[1] < $40) then
    Back;
end;

{ TBuffConvISO2022 }

procedure TBuffConvISO2022.Assign(Source: TBuffConverter);
begin
  inherited;
  if Source is TBuffConvISO2022 then
  begin
    FSet := TBuffConvISO2022(Source).FSet;
    FShiftSet := TBuffConvISO2022(Source).FShiftSet;
    FShifted := TBuffConvISO2022(Source).FShifted;
    FKatakana := TBuffConvISO2022(Source).FKatakana;
  end;
end;

function TBuffConvISO2022.NextChar: TBuffChar;
var
  B, Second: Word;
  Page: TBuffCodePage;
  Shift, Supplement: Boolean;
begin
  repeat
    B := GetNext;
    case B of
      $1B:
        begin
          B := GetNext;
          Shift := False;
          Supplement := False;
          Page := 0;
          if B = Ord('$') then
          begin
            B := GetNext;
            if (B = Ord('(')) or (B = Ord(')')) or (B = Ord('*')) then
            begin
              Shift := B <> Ord('(');
              B := GetNext;
            end;
            case B of
              Ord('@'), Ord('B'): Page := CP_EUC_JP;
              Ord('D'):
                begin
                  Page := -CP_EUC_JP;
                  Supplement := True;
                end;
              Ord('A'): Page := CP_EUC_CN;
              Ord('C'): Page := CP_EUC_KR;
            end;
            if Shift and not Supplement then
              FShiftSet := Page
            else
              FSet := Page;
          end
          else if B = Ord('(') then
          begin
            FSet := 0;
            FKatakana := GetNext = Ord('I');
          end
          else
            GetNext;
        end;
      $0E: FShifted := True;
      $0F: FShifted := False;
    else
      Break;
    end;
  until False;
  if (B = 10) or (B = 13) then
    FShifted := False;
  if (B < $21) or (B > $FF) then Exit(TBuffChar(B));
  if FShifted then
    Page := FShiftSet
  else
    Page := FSet;
  if B > $7E then
  begin
    { Katakana of half width may stand alone. }
    if (B >= $A1) and (B <= $DF) then Exit(TBuffChar($FF61 + B - $A1));
    Exit(Unknown);
  end;
  if Page = 0 then
  begin
    if FKatakana and (B <= $5F) then
      Exit(TBuffChar($FF61 + B - $21));
    Exit(TBuffChar(B));
  end;
  Second := GetNext;
  if (Second < $21) or (Second > $7E) then Exit(Unknown);
  if Page < 0 then
    Result := Convert(CP_EUC_JP, [$8F, B or $80, Second or $80], 3)[1]
  else
    Result := Lookup(Page, B or $80, Second or $80);
end;

procedure FreePages;
var
  I: Integer;
begin
  for I := 0 to High(Pages) do
    Pages[I].Free;
  Pages := nil;
end;

initialization
  InitCriticalSection(PagesLock);

finalization
  FreePages;
  DoneCriticalSection(PagesLock);
end.
