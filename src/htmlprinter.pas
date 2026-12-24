{-------------------------------------------------------------------------------
Version   11.10
Copyright (C) 2022-2023 by Bernd Gabriel.

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
-------------------------------------------------------------------------------}

{$I htmlcons.inc}

unit HtmlPrinter;


interface

uses
  Types, SysUtils, Classes, Contnrs, Vcl.Graphics, Vcl.Backend, Vcl.Printers,
  LclIntf, HtmlGlobals;

type
  { Draws everything Scale times as large on another context. The pages of a printer have many
    more units to an inch than the layout, that is made for the screen. With no other context
    nothing is drawn. }
  ThtScaledContext = class(TGraphicsContext)
  private
    FScale: Double;
    FTarget: TGraphicsContext;
    function Brush(const Spec: TBrushSpec): TBrushSpec;
    function Font(const Spec: TFontSpec): TFontSpec;
    function Middle(const P: TPoint): TPoint;
    function Pen(const Spec: TPenSpec): TPenSpec;
    function Size(Value: Integer): Integer;
    function Scaled(const R: TRect): TRect;
  public
    constructor Create(ATarget: TGraphicsContext; AScale: Double);
    procedure SaveState; override;
    procedure RestoreState; override;
    procedure Translate(X, Y: Integer); override;
    procedure ClipRect(const R: TRect); override;
    procedure FillRect(const R: TRect; Color: TColor); override;
    procedure Rectangle(const R: TRect; const PenSpec: TPenSpec; const BrushSpec: TBrushSpec); override;
    procedure RoundRect(const R: TRect; RX, RY: Integer; const PenSpec: TPenSpec;
      const BrushSpec: TBrushSpec); override;
    procedure Ellipse(const R: TRect; const PenSpec: TPenSpec; const BrushSpec: TBrushSpec); override;
    procedure Poly(const Points: TPointArray; Closed: Boolean; const PenSpec: TPenSpec;
      const BrushSpec: TBrushSpec); override;
    procedure DrawText(const R: TRect; const Text: string; const FontSpec: TFontSpec;
      Align: TAlignment; WordWrap: Boolean); override;
    procedure DrawCells(X, Y, CellWidth: Integer; const Text: string;
      const FontSpec: TFontSpec); override;
    procedure DrawBitmap(Bitmap: TBackendBitmap; const Dest, Source: TRect; Opacity: Byte); override;
    procedure DrawSteps(const Steps: TPathSteps; const Stroke: TStrokeSpec;
      const BrushSpec: TBrushSpec); override;
    procedure DrawTextAt(X, Baseline: Double; const Text: string; const FontSpec: TFontSpec;
      ASize: Double); override;
    procedure DrawTextUpAt(Baseline, Y: Double; const Text: string; const FontSpec: TFontSpec;
      ASize: Double); override;
  end;

  // BG, 19.02.2022: moved from vwPrint.pas
  { What a document is printed on }
  ThtPrinter = class(TComponent)
  private
    FCanvas: TCanvas;
    FPageNumber: Integer;
    FPrinting: Boolean;
    FTitle: ThtString;
  protected
    function GetContext: TGraphicsContext; virtual; abstract;
    function GetMargins: TRect; virtual;
    function GetPageHeight: Integer; virtual; abstract;
    function GetPageWidth: Integer; virtual; abstract;
    function GetPixelsPerInch: Integer; virtual; abstract;
    procedure DoBeginDoc; virtual; abstract;
    procedure DoNewPage; virtual; abstract;
    procedure DoEndDoc; virtual; abstract;
    procedure DoAbort; virtual; abstract;
    procedure CheckPrinting(Value: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure BeginDoc;
    procedure NewPage;
    procedure EndDoc;
    procedure Abort;
    { Makes a canvas for the page with UnitsPerInch units to an inch. The caller calls
      EndCanvas. }
    function BeginCanvas(UnitsPerInch: Integer): TCanvas;
    procedure EndCanvas;
    { How much of the paper cannot be printed on, at each side }
    property Margins: TRect read GetMargins;
    { The size of the printable part of the paper in PixelsPerInch units }
    property PageHeight: Integer read GetPageHeight;
    property PageNumber: Integer read FPageNumber;
    property PageWidth: Integer read GetPageWidth;
    property PixelsPerInch: Integer read GetPixelsPerInch;
    property Printing: Boolean read FPrinting; // becomes True in BeginDoc and back to False in EndDoc.
    property Title: ThtString read FTitle write FTitle;
  end;

  { The printer of the VCL }
  TvwPrinter = class(ThtPrinter)
  protected
    function GetContext: TGraphicsContext; override;
    function GetPageHeight: Integer; override;
    function GetPageWidth: Integer; override;
    function GetPixelsPerInch: Integer; override;
    procedure DoBeginDoc; override;
    procedure DoNewPage; override;
    procedure DoEndDoc; override;
    procedure DoAbort; override;
  end;

  { Prints into pictures of the pages, for a preview. The page is as large as that of the
    printer. }
  ThtBitmapPrinter = class(ThtPrinter)
  private
    FPages: TObjectList;
    FPixelsPerInch: Integer;
    function GetPage(Index: Integer): TBitmap;
    function GetPageCount: Integer;
  protected
    function GetContext: TGraphicsContext; override;
    function GetPageHeight: Integer; override;
    function GetPageWidth: Integer; override;
    function GetPixelsPerInch: Integer; override;
    procedure DoBeginDoc; override;
    procedure DoNewPage; override;
    procedure DoEndDoc; override;
    procedure DoAbort; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    property PageCount: Integer read GetPageCount;
    property Pages[Index: Integer]: TBitmap read GetPage;
  published
    { How large the pictures become }
    property PreviewPixelsPerInch: Integer read FPixelsPerInch write FPixelsPerInch default 96;
  end;

  { Prints nothing, to count the pages. }
  ThtNullPrinter = class(TvwPrinter)
  protected
    function GetContext: TGraphicsContext; override;
    procedure DoBeginDoc; override;
    procedure DoNewPage; override;
    procedure DoEndDoc; override;
    procedure DoAbort; override;
  end;

  TPageEvent = procedure(Sender: TObject; NumPage: Integer; var StopPrinting: Boolean) of object;

implementation

{ ThtScaledContext }

constructor ThtScaledContext.Create(ATarget: TGraphicsContext; AScale: Double);
begin
  inherited Create;
  FTarget := ATarget;
  FScale := AScale;
end;

function ThtScaledContext.Size(Value: Integer): Integer;
begin
  Result := Round(Value * FScale);
end;

function ThtScaledContext.Scaled(const R: TRect): TRect;
begin
  Result := Rect(Size(R.Left), Size(R.Top), Size(R.Right), Size(R.Bottom));
end;

{ Lines go through the middle of a pixel. }
function ThtScaledContext.Middle(const P: TPoint): TPoint;
begin
  Result := Point(Trunc((P.X + 0.5) * FScale), Trunc((P.Y + 0.5) * FScale));
end;

function ThtScaledContext.Pen(const Spec: TPenSpec): TPenSpec;
begin
  Result := Spec;
  if Spec.Width > 0 then
  begin
    Result.Width := Size(Spec.Width);
    if Result.Width < 1 then
      Result.Width := 1;
  end;
end;

function ThtScaledContext.Brush(const Spec: TBrushSpec): TBrushSpec;
begin
  Result := Spec;
end;

function ThtScaledContext.Font(const Spec: TFontSpec): TFontSpec;
begin
  Result := Spec;
  Result.Height := Size(Spec.Height);
end;

procedure ThtScaledContext.SaveState;
begin
  if FTarget <> nil then
    FTarget.SaveState;
end;

procedure ThtScaledContext.RestoreState;
begin
  if FTarget <> nil then
    FTarget.RestoreState;
end;

procedure ThtScaledContext.Translate(X, Y: Integer);
begin
  if FTarget <> nil then
    FTarget.Translate(Size(X), Size(Y));
end;

procedure ThtScaledContext.ClipRect(const R: TRect);
begin
  if FTarget <> nil then
    FTarget.ClipRect(Scaled(R));
end;

procedure ThtScaledContext.FillRect(const R: TRect; Color: TColor);
begin
  if FTarget <> nil then
    FTarget.FillRect(Scaled(R), Color);
end;

procedure ThtScaledContext.Rectangle(const R: TRect; const PenSpec: TPenSpec;
  const BrushSpec: TBrushSpec);
begin
  if FTarget <> nil then
    FTarget.Rectangle(Scaled(R), Pen(PenSpec), Brush(BrushSpec));
end;

procedure ThtScaledContext.RoundRect(const R: TRect; RX, RY: Integer; const PenSpec: TPenSpec;
  const BrushSpec: TBrushSpec);
begin
  if FTarget <> nil then
    FTarget.RoundRect(Scaled(R), Size(RX), Size(RY), Pen(PenSpec), Brush(BrushSpec));
end;

procedure ThtScaledContext.Ellipse(const R: TRect; const PenSpec: TPenSpec;
  const BrushSpec: TBrushSpec);
begin
  if FTarget <> nil then
    FTarget.Ellipse(Scaled(R), Pen(PenSpec), Brush(BrushSpec));
end;

procedure ThtScaledContext.Poly(const Points: TPointArray; Closed: Boolean;
  const PenSpec: TPenSpec; const BrushSpec: TBrushSpec);
var
  I: Integer;
  Moved: TPointArray;
begin
  if FTarget = nil then
    Exit;
  SetLength(Moved, Length(Points));
  for I := 0 to High(Points) do
    Moved[I] := Middle(Points[I]);
  FTarget.Poly(Moved, Closed, Pen(PenSpec), Brush(BrushSpec));
end;

procedure ThtScaledContext.DrawText(const R: TRect; const Text: string;
  const FontSpec: TFontSpec; Align: TAlignment; WordWrap: Boolean);
begin
  if FTarget <> nil then
    FTarget.DrawText(Scaled(R), Text, Font(FontSpec), Align, WordWrap);
end;

procedure ThtScaledContext.DrawCells(X, Y, CellWidth: Integer; const Text: string;
  const FontSpec: TFontSpec);
begin
  if FTarget <> nil then
    FTarget.DrawCells(Size(X), Size(Y), Size(CellWidth), Text, Font(FontSpec));
end;

procedure ThtScaledContext.DrawBitmap(Bitmap: TBackendBitmap; const Dest, Source: TRect;
  Opacity: Byte);
begin
  if FTarget <> nil then
    FTarget.DrawBitmap(Bitmap, Scaled(Dest), Source, Opacity);
end;

procedure ThtScaledContext.DrawSteps(const Steps: TPathSteps; const Stroke: TStrokeSpec;
  const BrushSpec: TBrushSpec);
var
  I: Integer;
  Moved: TPathSteps;
  Line: TStrokeSpec;
begin
  if FTarget = nil then
    Exit;
  Moved := Copy(Steps);
  for I := 0 to High(Moved) do
  begin
    Moved[I].X := Moved[I].X * FScale;
    Moved[I].Y := Moved[I].Y * FScale;
    Moved[I].X1 := Moved[I].X1 * FScale;
    Moved[I].Y1 := Moved[I].Y1 * FScale;
    Moved[I].X2 := Moved[I].X2 * FScale;
    Moved[I].Y2 := Moved[I].Y2 * FScale;
  end;
  Line.Color := Stroke.Color;
  Line.Width := Stroke.Width * FScale;
  SetLength(Line.Dash, Length(Stroke.Dash));
  for I := 0 to High(Line.Dash) do
    Line.Dash[I] := Stroke.Dash[I] * FScale;
  FTarget.DrawSteps(Moved, Line, BrushSpec);
end;

procedure ThtScaledContext.DrawTextAt(X, Baseline: Double; const Text: string;
  const FontSpec: TFontSpec; ASize: Double);
begin
  if FTarget <> nil then
    FTarget.DrawTextAt(X * FScale, Baseline * FScale, Text, Font(FontSpec), ASize * FScale);
end;

procedure ThtScaledContext.DrawTextUpAt(Baseline, Y: Double; const Text: string;
  const FontSpec: TFontSpec; ASize: Double);
begin
  if FTarget <> nil then
    FTarget.DrawTextUpAt(Baseline * FScale, Y * FScale, Text, Font(FontSpec), ASize * FScale);
end;

{ ThtPrinter }

constructor ThtPrinter.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
end;

destructor ThtPrinter.Destroy;
begin
  EndCanvas;
  inherited Destroy;
end;

function ThtPrinter.GetMargins: TRect;
var
  Paper: TPaperSpec;
begin
  Backend.GetPaper(Printer.Orientation = poLandscape, Paper);
  Result.Left := MulDiv(Paper.Printable.Left, PixelsPerInch, PrintResolution);
  Result.Top := MulDiv(Paper.Printable.Top, PixelsPerInch, PrintResolution);
  Result.Right := MulDiv(Paper.Width - Paper.Printable.Right, PixelsPerInch, PrintResolution);
  Result.Bottom := MulDiv(Paper.Height - Paper.Printable.Bottom, PixelsPerInch, PrintResolution);
end;

procedure ThtPrinter.CheckPrinting(Value: Boolean);
begin
  if Printing <> Value then
    if Value then
      raise EPrinter.Create('Printer is not currently printing')
    else
      raise EPrinter.Create('Printing in progress');
end;

function ThtPrinter.BeginCanvas(UnitsPerInch: Integer): TCanvas;
begin
  EndCanvas;
  FCanvas := TCanvas.Create;
  FCanvas.Context := ThtScaledContext.Create(GetContext, PixelsPerInch / UnitsPerInch);
  Result := FCanvas;
end;

procedure ThtPrinter.EndCanvas;
var
  Context: TGraphicsContext;
begin
  if FCanvas = nil then
    Exit;
  ReleaseCanvas(FCanvas);
  Context := FCanvas.Context;
  FCanvas.Context := nil;
  Context.Free;
  FreeAndNil(FCanvas);
end;

procedure ThtPrinter.BeginDoc;
begin
  CheckPrinting(False);
  DoBeginDoc;
  FPrinting := True;
  FPageNumber := 1;
end;

procedure ThtPrinter.NewPage;
begin
  CheckPrinting(True);
  EndCanvas;
  DoNewPage;
  Inc(FPageNumber);
end;

procedure ThtPrinter.EndDoc;
begin
  CheckPrinting(True);
  EndCanvas;
  FPrinting := False;
  DoEndDoc;
end;

procedure ThtPrinter.Abort;
begin
  CheckPrinting(True);
  EndCanvas;
  FPrinting := False;
  DoAbort;
end;

{ TvwPrinter }

function TvwPrinter.GetContext: TGraphicsContext;
begin
  Result := Printer.Canvas.Context;
end;

function TvwPrinter.GetPageHeight: Integer;
begin
  Result := Printer.PageHeight;
end;

function TvwPrinter.GetPageWidth: Integer;
begin
  Result := Printer.PageWidth;
end;

function TvwPrinter.GetPixelsPerInch: Integer;
begin
  Result := Printer.PixelsPerInch;
end;

procedure TvwPrinter.DoBeginDoc;
begin
  if Title <> '' then
    Printer.Title := htStringToString(Title);
  Printer.BeginDoc;
end;

procedure TvwPrinter.DoNewPage;
begin
  Printer.NewPage;
end;

procedure TvwPrinter.DoEndDoc;
begin
  Printer.EndDoc;
end;

procedure TvwPrinter.DoAbort;
begin
  Printer.Abort;
end;

{ ThtNullPrinter }

function ThtNullPrinter.GetContext: TGraphicsContext;
begin
  Result := nil;
end;

procedure ThtNullPrinter.DoBeginDoc;
begin
end;

procedure ThtNullPrinter.DoNewPage;
begin
end;

procedure ThtNullPrinter.DoEndDoc;
begin
end;

procedure ThtNullPrinter.DoAbort;
begin
end;

{ ThtBitmapPrinter }

constructor ThtBitmapPrinter.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FPages := TObjectList.Create;
  FPixelsPerInch := 96;
end;

destructor ThtBitmapPrinter.Destroy;
begin
  EndCanvas;
  FPages.Free;
  inherited Destroy;
end;

function ThtBitmapPrinter.GetPage(Index: Integer): TBitmap;
begin
  Result := TBitmap(FPages[Index]);
end;

function ThtBitmapPrinter.GetPageCount: Integer;
begin
  Result := FPages.Count;
end;

function ThtBitmapPrinter.GetContext: TGraphicsContext;
begin
  Result := Pages[PageCount - 1].Canvas.Context;
end;

function ThtBitmapPrinter.GetPageHeight: Integer;
begin
  Result := MulDiv(Printer.PageHeight, FPixelsPerInch, Printer.PixelsPerInch);
end;

function ThtBitmapPrinter.GetPageWidth: Integer;
begin
  Result := MulDiv(Printer.PageWidth, FPixelsPerInch, Printer.PixelsPerInch);
end;

function ThtBitmapPrinter.GetPixelsPerInch: Integer;
begin
  Result := FPixelsPerInch;
end;

procedure ThtBitmapPrinter.DoBeginDoc;
begin
  FPages.Clear;
  DoNewPage;
end;

procedure ThtBitmapPrinter.DoNewPage;
var
  Bitmap: TBitmap;
begin
  Bitmap := TBitmap.Create;
  FPages.Add(Bitmap);
  Bitmap.PixelFormat := pf24bit;
  Bitmap.SetSize(PageWidth, PageHeight);
  Bitmap.Canvas.Brush.Color := clWhite;
  Bitmap.Canvas.FillRect(Rect(0, 0, Bitmap.Width, Bitmap.Height));
end;

procedure ThtBitmapPrinter.DoEndDoc;
begin
end;

procedure ThtBitmapPrinter.DoAbort;
begin
  FPages.Clear;
end;

end.
