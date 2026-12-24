{ Lists of UTF-16 strings, with the methods of TStrings and TStringList that HtmlViewer and its
  programs use. Free Pascal has them only for strings of bytes.

  This is new code. The unit unicodestringslcl of the original is not used. }
unit HtmlStrings;

{$mode delphi}{$H+}

interface

uses
  SysUtils, Classes;

type
  TUnicodeStrings = class(TPersistent)
  private
    function GetName(Index: Integer): UnicodeString;
    function GetText: UnicodeString;
    function GetValue(const Name: UnicodeString): UnicodeString;
    function GetValueFromIndex(Index: Integer): UnicodeString;
    procedure SetText(const Value: UnicodeString);
    procedure SetValue(const Name, Value: UnicodeString);
  protected
    FUpdateCount: Integer;
    function Get(Index: Integer): UnicodeString; virtual; abstract;
    function GetCapacity: Integer; virtual;
    function GetCount: Integer; virtual; abstract;
    function GetObject(Index: Integer): TObject; virtual;
    procedure Put(Index: Integer; const S: UnicodeString); virtual; abstract;
    procedure PutObject(Index: Integer; AObject: TObject); virtual;
    procedure SetCapacity(Value: Integer); virtual;
    procedure SetUpdateState(Updating: Boolean); virtual;
    function DoCompareText(const S1, S2: UnicodeString): PtrInt; virtual;
  public
    procedure Assign(Source: TPersistent); override;
    function Add(const S: UnicodeString): Integer; virtual;
    function AddObject(const S: UnicodeString; AObject: TObject): Integer; virtual;
    procedure Append(const S: UnicodeString);
    procedure AddStrings(Source: TUnicodeStrings); virtual;
    procedure BeginUpdate;
    procedure EndUpdate;
    procedure Clear; virtual; abstract;
    procedure Delete(Index: Integer); virtual; abstract;
    procedure Exchange(Index1, Index2: Integer); virtual;
    procedure Move(CurIndex, NewIndex: Integer); virtual;
    function IndexOf(const S: UnicodeString): Integer; virtual;
    function IndexOfName(const Name: UnicodeString): Integer; virtual;
    function IndexOfObject(AObject: TObject): Integer; virtual;
    procedure Insert(Index: Integer; const S: UnicodeString); virtual; abstract;
    procedure InsertObject(Index: Integer; const S: UnicodeString; AObject: TObject); virtual;
    { Files are UTF-8, or UTF-16 with a mark at the begin. }
    procedure LoadFromFile(const FileName: string); virtual;
    procedure LoadFromStream(Stream: TStream); virtual;
    procedure SaveToFile(const FileName: string); virtual;
    procedure SaveToStream(Stream: TStream); virtual;
    property Capacity: Integer read GetCapacity write SetCapacity;
    property Count: Integer read GetCount;
    property Names[Index: Integer]: UnicodeString read GetName;
    property Objects[Index: Integer]: TObject read GetObject write PutObject;
    property Strings[Index: Integer]: UnicodeString read Get write Put; default;
    property Text: UnicodeString read GetText write SetText;
    property ValueFromIndex[Index: Integer]: UnicodeString read GetValueFromIndex;
    property Values[const Name: UnicodeString]: UnicodeString read GetValue write SetValue;
  end;

  TUnicodeStringList = class;
  TUnicodeStringListSortCompare = function(List: TUnicodeStringList;
    Index1, Index2: Integer): Integer;

  TUnicodeStringList = class(TUnicodeStrings)
  private type
    TItem = record
      Text: UnicodeString;
      Obj: TObject;
    end;
  private
    FItems: array of TItem;
    FCount: Integer;
    FCaseSensitive, FOwnsObjects, FSorted: Boolean;
    FDuplicates: TDuplicates;
    FOnChange, FOnChanging: TNotifyEvent;
    procedure Check(Index, Limit: Integer);
    procedure SetCaseSensitive(Value: Boolean);
    procedure SetSorted(Value: Boolean);
    procedure QuickSort(L, R: Integer; Compare: TUnicodeStringListSortCompare);
  protected
    procedure Changed; virtual;
    procedure Changing; virtual;
    function Get(Index: Integer): UnicodeString; override;
    function GetCapacity: Integer; override;
    function GetCount: Integer; override;
    function GetObject(Index: Integer): TObject; override;
    procedure Put(Index: Integer; const S: UnicodeString); override;
    procedure PutObject(Index: Integer; AObject: TObject); override;
    procedure SetCapacity(Value: Integer); override;
    procedure SetUpdateState(Updating: Boolean); override;
    procedure InsertItem(Index: Integer; const S: UnicodeString; AObject: TObject); virtual;
    function DoCompareText(const S1, S2: UnicodeString): PtrInt; override;
  public
    destructor Destroy; override;
    function Add(const S: UnicodeString): Integer; override;
    function AddObject(const S: UnicodeString; AObject: TObject): Integer; override;
    procedure Clear; override;
    procedure Delete(Index: Integer); override;
    procedure Exchange(Index1, Index2: Integer); override;
    function Find(const S: UnicodeString; out Index: Integer): Boolean; virtual;
    function IndexOf(const S: UnicodeString): Integer; override;
    procedure Insert(Index: Integer; const S: UnicodeString); override;
    procedure InsertObject(Index: Integer; const S: UnicodeString; AObject: TObject); override;
    procedure Sort; virtual;
    procedure CustomSort(Compare: TUnicodeStringListSortCompare); virtual;
    property CaseSensitive: Boolean read FCaseSensitive write SetCaseSensitive;
    property Duplicates: TDuplicates read FDuplicates write FDuplicates;
    property OwnsObjects: Boolean read FOwnsObjects write FOwnsObjects;
    property Sorted: Boolean read FSorted write SetSorted;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnChanging: TNotifyEvent read FOnChanging write FOnChanging;
  end;

implementation

{ TUnicodeStrings }

procedure TUnicodeStrings.Assign(Source: TPersistent);
var
  I: Integer;
begin
  if Source is TUnicodeStrings then
  begin
    BeginUpdate;
    try
      Clear;
      AddStrings(TUnicodeStrings(Source));
    finally
      EndUpdate;
    end;
  end
  else if Source is TStrings then
  begin
    BeginUpdate;
    try
      Clear;
      for I := 0 to TStrings(Source).Count - 1 do
        AddObject(UTF8Decode(TStrings(Source)[I]), TStrings(Source).Objects[I]);
    finally
      EndUpdate;
    end;
  end
  else
    inherited Assign(Source);
end;

function TUnicodeStrings.Add(const S: UnicodeString): Integer;
begin
  Result := Count;
  Insert(Result, S);
end;

function TUnicodeStrings.AddObject(const S: UnicodeString; AObject: TObject): Integer;
begin
  Result := Add(S);
  Objects[Result] := AObject;
end;

procedure TUnicodeStrings.Append(const S: UnicodeString);
begin
  Add(S);
end;

procedure TUnicodeStrings.AddStrings(Source: TUnicodeStrings);
var
  I: Integer;
begin
  BeginUpdate;
  try
    for I := 0 to Source.Count - 1 do
      AddObject(Source[I], Source.Objects[I]);
  finally
    EndUpdate;
  end;
end;

procedure TUnicodeStrings.BeginUpdate;
begin
  if FUpdateCount = 0 then
    SetUpdateState(True);
  Inc(FUpdateCount);
end;

procedure TUnicodeStrings.EndUpdate;
begin
  Dec(FUpdateCount);
  if FUpdateCount = 0 then
    SetUpdateState(False);
end;

procedure TUnicodeStrings.Exchange(Index1, Index2: Integer);
var
  S: UnicodeString;
  O: TObject;
begin
  S := Strings[Index1];
  O := Objects[Index1];
  Strings[Index1] := Strings[Index2];
  Objects[Index1] := Objects[Index2];
  Strings[Index2] := S;
  Objects[Index2] := O;
end;

procedure TUnicodeStrings.Move(CurIndex, NewIndex: Integer);
var
  S: UnicodeString;
  O: TObject;
begin
  if CurIndex = NewIndex then Exit;
  BeginUpdate;
  try
    S := Strings[CurIndex];
    O := Objects[CurIndex];
    { The object only moves. }
    Objects[CurIndex] := nil;
    Delete(CurIndex);
    InsertObject(NewIndex, S, O);
  finally
    EndUpdate;
  end;
end;

function TUnicodeStrings.DoCompareText(const S1, S2: UnicodeString): PtrInt;
begin
  Result := UnicodeCompareText(S1, S2);
end;

function TUnicodeStrings.IndexOf(const S: UnicodeString): Integer;
begin
  for Result := 0 to Count - 1 do
    if DoCompareText(Strings[Result], S) = 0 then Exit;
  Result := -1;
end;

function TUnicodeStrings.IndexOfName(const Name: UnicodeString): Integer;
begin
  for Result := 0 to Count - 1 do
    if (Pos(UnicodeString('='), Strings[Result]) > 0) and
      (DoCompareText(Names[Result], Name) = 0) then Exit;
  Result := -1;
end;

function TUnicodeStrings.IndexOfObject(AObject: TObject): Integer;
begin
  for Result := 0 to Count - 1 do
    if Objects[Result] = AObject then Exit;
  Result := -1;
end;

procedure TUnicodeStrings.InsertObject(Index: Integer; const S: UnicodeString; AObject: TObject);
begin
  Insert(Index, S);
  Objects[Index] := AObject;
end;

function TUnicodeStrings.GetCapacity: Integer;
begin
  Result := Count;
end;

procedure TUnicodeStrings.SetCapacity(Value: Integer);
begin
end;

function TUnicodeStrings.GetObject(Index: Integer): TObject;
begin
  Result := nil;
end;

procedure TUnicodeStrings.PutObject(Index: Integer; AObject: TObject);
begin
end;

procedure TUnicodeStrings.SetUpdateState(Updating: Boolean);
begin
end;

function TUnicodeStrings.GetName(Index: Integer): UnicodeString;
var
  At: SizeInt;
begin
  Result := Strings[Index];
  At := Pos(UnicodeString('='), Result);
  SetLength(Result, At - Ord(At > 0));
end;

function TUnicodeStrings.GetValueFromIndex(Index: Integer): UnicodeString;
begin
  Result := Strings[Index];
  System.Delete(Result, 1, Pos(UnicodeString('='), Result));
end;

function TUnicodeStrings.GetValue(const Name: UnicodeString): UnicodeString;
var
  I: Integer;
begin
  I := IndexOfName(Name);
  if I < 0 then
    Result := ''
  else
    Result := ValueFromIndex[I];
end;

procedure TUnicodeStrings.SetValue(const Name, Value: UnicodeString);
var
  I: Integer;
begin
  I := IndexOfName(Name);
  if Value = '' then
  begin
    if I >= 0 then
      Delete(I);
  end
  else if I < 0 then
    Add(Name + '=' + Value)
  else
    Strings[I] := Name + '=' + Value;
end;

function TUnicodeStrings.GetText: UnicodeString;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Count - 1 do
    Result := Result + Strings[I] + UnicodeString(sLineBreak);
end;

procedure TUnicodeStrings.SetText(const Value: UnicodeString);
var
  I, First: Integer;
begin
  BeginUpdate;
  try
    Clear;
    First := 1;
    I := 1;
    while I <= Length(Value) do
    begin
      if (Value[I] = #13) or (Value[I] = #10) then
      begin
        Add(Copy(Value, First, I - First));
        if (Value[I] = #13) and (I < Length(Value)) and (Value[I + 1] = #10) then
          Inc(I);
        First := I + 1;
      end;
      Inc(I);
    end;
    if First <= Length(Value) then
      Add(Copy(Value, First, MaxInt));
  finally
    EndUpdate;
  end;
end;

procedure TUnicodeStrings.LoadFromFile(const FileName: string);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;

procedure TUnicodeStrings.LoadFromStream(Stream: TStream);
var
  Bytes: TBytes;
  Encoding: TEncoding;
  Skip: Integer;
begin
  SetLength(Bytes, Stream.Size - Stream.Position);
  if Bytes <> nil then
    Stream.ReadBuffer(Bytes[0], Length(Bytes));
  Encoding := nil;
  Skip := TEncoding.GetBufferEncoding(Bytes, Encoding, TEncoding.UTF8);
  Text := Encoding.GetString(Bytes, Skip, Length(Bytes) - Skip);
end;

procedure TUnicodeStrings.SaveToFile(const FileName: string);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    SaveToStream(Stream);
  finally
    Stream.Free;
  end;
end;

procedure TUnicodeStrings.SaveToStream(Stream: TStream);
var
  S: UTF8String;
begin
  S := UTF8Encode(Text);
  if S <> '' then
    Stream.WriteBuffer(S[1], Length(S));
end;

{ TUnicodeStringList }

destructor TUnicodeStringList.Destroy;
begin
  FOnChange := nil;
  FOnChanging := nil;
  Clear;
  inherited;
end;

procedure TUnicodeStringList.Check(Index, Limit: Integer);
begin
  if (Index < 0) or (Index >= Limit) then
    raise EStringListError.CreateFmt('List index (%d) out of bounds', [Index]);
end;

procedure TUnicodeStringList.Changed;
begin
  if (FUpdateCount = 0) and Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TUnicodeStringList.Changing;
begin
  if (FUpdateCount = 0) and Assigned(FOnChanging) then
    FOnChanging(Self);
end;

procedure TUnicodeStringList.SetUpdateState(Updating: Boolean);
begin
  if Updating then
    Changing
  else
    Changed;
end;

function TUnicodeStringList.DoCompareText(const S1, S2: UnicodeString): PtrInt;
begin
  if FCaseSensitive then
    Result := UnicodeCompareStr(S1, S2)
  else
    Result := UnicodeCompareText(S1, S2);
end;

function TUnicodeStringList.Get(Index: Integer): UnicodeString;
begin
  Check(Index, FCount);
  Result := FItems[Index].Text;
end;

function TUnicodeStringList.GetCapacity: Integer;
begin
  Result := Length(FItems);
end;

procedure TUnicodeStringList.SetCapacity(Value: Integer);
begin
  if Value >= FCount then
    SetLength(FItems, Value);
end;

function TUnicodeStringList.GetCount: Integer;
begin
  Result := FCount;
end;

function TUnicodeStringList.GetObject(Index: Integer): TObject;
begin
  Check(Index, FCount);
  Result := FItems[Index].Obj;
end;

procedure TUnicodeStringList.Put(Index: Integer; const S: UnicodeString);
begin
  if FSorted then
    raise EStringListError.Create('Operation not allowed on sorted list');
  Check(Index, FCount);
  Changing;
  FItems[Index].Text := S;
  Changed;
end;

procedure TUnicodeStringList.PutObject(Index: Integer; AObject: TObject);
begin
  Check(Index, FCount);
  Changing;
  FItems[Index].Obj := AObject;
  Changed;
end;

procedure TUnicodeStringList.InsertItem(Index: Integer; const S: UnicodeString; AObject: TObject);
begin
  Changing;
  if FCount = Length(FItems) then
    SetLength(FItems, FCount + FCount div 2 + 8);
  if Index < FCount then
    System.Move(FItems[Index], FItems[Index + 1], (FCount - Index) * SizeOf(TItem));
  { The string there belongs to the item behind it now. }
  Pointer(FItems[Index].Text) := nil;
  FItems[Index].Text := S;
  FItems[Index].Obj := AObject;
  Inc(FCount);
  Changed;
end;

function TUnicodeStringList.Add(const S: UnicodeString): Integer;
begin
  Result := AddObject(S, nil);
end;

function TUnicodeStringList.AddObject(const S: UnicodeString; AObject: TObject): Integer;
begin
  if not FSorted then
    Result := FCount
  else if Find(S, Result) then
    case FDuplicates of
      dupIgnore: Exit;
      dupError: raise EStringListError.Create('String list does not allow duplicates');
    end;
  InsertItem(Result, S, AObject);
end;

procedure TUnicodeStringList.Insert(Index: Integer; const S: UnicodeString);
begin
  InsertObject(Index, S, nil);
end;

procedure TUnicodeStringList.InsertObject(Index: Integer; const S: UnicodeString; AObject: TObject);
begin
  if FSorted then
    raise EStringListError.Create('Operation not allowed on sorted list');
  Check(Index, FCount + 1);
  InsertItem(Index, S, AObject);
end;

procedure TUnicodeStringList.Clear;
var
  I: Integer;
begin
  if FCount = 0 then Exit;
  Changing;
  if FOwnsObjects then
    for I := 0 to FCount - 1 do
      FreeAndNil(FItems[I].Obj);
  FCount := 0;
  FItems := nil;
  Changed;
end;

procedure TUnicodeStringList.Delete(Index: Integer);
begin
  Check(Index, FCount);
  Changing;
  if FOwnsObjects then
    FreeAndNil(FItems[Index].Obj);
  FItems[Index].Text := '';
  Dec(FCount);
  if Index < FCount then
  begin
    System.Move(FItems[Index + 1], FItems[Index], (FCount - Index) * SizeOf(TItem));
    Pointer(FItems[FCount].Text) := nil;
  end;
  FItems[FCount].Obj := nil;
  Changed;
end;

procedure TUnicodeStringList.Exchange(Index1, Index2: Integer);
var
  Item: TItem;
begin
  Check(Index1, FCount);
  Check(Index2, FCount);
  Changing;
  Item := FItems[Index1];
  FItems[Index1] := FItems[Index2];
  FItems[Index2] := Item;
  Changed;
end;

function TUnicodeStringList.Find(const S: UnicodeString; out Index: Integer): Boolean;
var
  L, R, Middle: Integer;
begin
  { The place of the first one that is not before S }
  L := 0;
  R := FCount;
  while L < R do
  begin
    Middle := (L + R) div 2;
    if DoCompareText(FItems[Middle].Text, S) < 0 then
      L := Middle + 1
    else
      R := Middle;
  end;
  Index := L;
  Result := (L < FCount) and (DoCompareText(FItems[L].Text, S) = 0);
end;

function TUnicodeStringList.IndexOf(const S: UnicodeString): Integer;
begin
  if not FSorted then
    Result := inherited IndexOf(S)
  else if not Find(S, Result) then
    Result := -1;
end;

procedure TUnicodeStringList.SetCaseSensitive(Value: Boolean);
begin
  if FCaseSensitive = Value then Exit;
  FCaseSensitive := Value;
  if FSorted then
    Sort;
end;

procedure TUnicodeStringList.SetSorted(Value: Boolean);
begin
  if FSorted = Value then Exit;
  if Value then
    Sort;
  FSorted := Value;
end;

function CompareItems(List: TUnicodeStringList; Index1, Index2: Integer): Integer;
begin
  Result := List.DoCompareText(List.FItems[Index1].Text, List.FItems[Index2].Text);
end;

procedure TUnicodeStringList.Sort;
begin
  CustomSort(CompareItems);
end;

procedure TUnicodeStringList.CustomSort(Compare: TUnicodeStringListSortCompare);
begin
  if FCount < 2 then Exit;
  Changing;
  QuickSort(0, FCount - 1, Compare);
  Changed;
end;

procedure TUnicodeStringList.QuickSort(L, R: Integer; Compare: TUnicodeStringListSortCompare);
var
  I, J, Pivot: Integer;
  Item: TItem;
begin
  while L < R do
  begin
    I := L;
    J := R;
    Pivot := (L + R) div 2;
    repeat
      while Compare(Self, I, Pivot) < 0 do Inc(I);
      while Compare(Self, J, Pivot) > 0 do Dec(J);
      if I <= J then
      begin
        Item := FItems[I];
        FItems[I] := FItems[J];
        FItems[J] := Item;
        if Pivot = I then
          Pivot := J
        else if Pivot = J then
          Pivot := I;
        Inc(I);
        Dec(J);
      end;
    until I > J;
    if L < J then
      QuickSort(L, J, Compare);
    L := I;
  end;
end;

end.
