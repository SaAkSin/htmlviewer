{
Version   11.10
Copyright (c) 1995-2008 by L. David Baldwin,
Copyright (c) 2008-2022 by HtmlViewer Team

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

Note that the source modules HTMLGIF1.PAS and DITHERUNIT.PAS
are covered by separate copyright notices located in those modules.
}

{$I htmlcons.inc}

unit HtmlImages;

interface

uses
  SysUtils, Classes,
  LclIntf, LclType, Contnrs, Vcl.Graphics, Vcl.Forms, Vcl.Controls,
  Types,
  Math,
  Vcl.Imaging.jpeg, Vcl.Imaging.pngimage,
  URLSubs,
  HtmlCaches,
  HtmlGlobals,
  HTMLGif2,
  StyleTypes;

const
  HandCursor = crHandPoint; //10101;
  OldThickIBeamCursor = 2;
  UpDownCursor = 10103;
  UpOnlyCursor = 10104;
  DownOnlyCursor = 10105;

type

//------------------------------------------------------------------------------
// ThtImage is an image wrapper.
//------------------------------------------------------------------------------
// It is used in place of any bitmap / image type used in HtmlViewer < 11.
// Currently it supports ThtBitmap, (animated) TGifImage, TGpImage or ThtMetafile
// It replaces the unspecific TgpObject and TBitmapItem of the old image cache.
//------------------------------------------------------------------------------

  ThtImageTransparency = (itrNone, itrIntrinsic, itrLLCorner);

  //BG, 09.04.2011
  ThtImage = class(ThtCachable)
  protected
    function GetBitmap: TBitmap; virtual; abstract;
    function GetGraphic: TGraphic; virtual;
    function GetImageHeight: Integer; virtual; abstract;
    function GetImageWidth: Integer; virtual; abstract;
    function GetAnimate: Boolean; virtual;
    procedure SetAnimate(const Value: Boolean); virtual;

    function EnlargeBitmap(Bitmap: TBitmap; W, H: Integer): TBitmap; virtual;
    function EnlargeImage(W, H: Integer): ThtImage; virtual;
  public
    Transp: ThtImageTransparency; {where the transparency in the pixels comes from}
    constructor Create(Tr: ThtImageTransparency); overload;
    function Clone: ThtImage; virtual;

    procedure TileImage(PRec: PtPositionRec; DstW, DstH: Integer; var TiledImage: ThtImage); virtual;

    procedure Draw(Canvas: TCanvas; X, Y, W, H: Integer); virtual;
    procedure Print(Canvas: TCanvas; X, Y, W, H: Integer; BgColor: TColor); virtual;
    procedure DrawTiled(Canvas: TCanvas; XStart, YStart, XEnd, YEnd, W, H: Integer); virtual;
    procedure PrintTiled(Canvas: TCanvas; XStart, YStart, XEnd, YEnd, W, H: Integer; BgColor: TColor); virtual;
    // used to draw/print background images.
    // BG, 06.09.2015: Currently only ThtBitmapImage and ThtGdipImage implement these methods.
    procedure DrawUnstretched(Canvas: TCanvas; X, Y, W, H, SrcX, SrcY: Integer; FillBackground: Boolean); virtual;
    procedure PrintUnstretched(Canvas: TCanvas; X, Y, W, H, SrcX, SrcY: Integer; FillBackground: Boolean); virtual;

    function IsAnimated: Boolean; virtual;
    property Bitmap: TBitmap read GetBitmap;
    property Graphic: TGraphic read GetGraphic;
    property Height: Integer read GetImageHeight;
    property Width: Integer read GetImageWidth;
    property Animate: Boolean read GetAnimate write SetAnimate;
  end;

{$ifdef UseGenerics}
  ThtImageList = class(TObjectList<ThtImage>);
{$else}
  ThtImageList = class(TObjectList)
  private
    function Get(Index: Integer): ThtImage; {$ifdef UseInline} inline; {$endif}
  public
    property Items[Index: Integer]: ThtImage read Get; default;
  end;
{$endif}

  TGetImageEvent = function(Sender: TObject; const Url: ThtString): ThtImage of object;

//------------------------------------------------------------------------------
// ThtImageCache is the image cache, that holds the above image wrappers.
//------------------------------------------------------------------------------

  ThtImageCache = class(ThtCache)
  {a list of image filenames and their ThtImages}
  public
    constructor Create;
    destructor Destroy; override;
    function AddObject(const S: ThtString; AObject: ThtImage): Integer; reintroduce; {$ifdef UseInline} inline; {$endif}
    // InsertImage(): Get the proper Index by using Find().
    procedure InsertImage(Index: Integer; const S: ThtString; AObject: ThtImage); {$ifdef UseInline} inline; {$endif}
    function GetImage(I: Integer): ThtImage; {$ifdef UseInline} inline; {$endif}
  end;

//------------------------------------------------------------------------------
// always supported image kinds: bitmap and (animated) gif.
//------------------------------------------------------------------------------
// optionally supported image kinds:
// if NoGDIPlus  is not defined: png, tiff, ico, cur, ...
// if NoMetafile is not defined: metafile,
//------------------------------------------------------------------------------

  //BG, 11.01.2015: remember bitmap etc. until it is inserted:
  ThtBitmapToInsert = class
  public
    Bitmap: TBitmap;
    Color: TColor;
    Transp: ThtImageTransparency;
    OwnsBitmap: Boolean;
    constructor Create(AImage: TBitmap; ATransp: ThtImageTransparency; AColor: TColor; AOwnsBitmap: Boolean = True); overload;
  end;

  //BG, 09.04.2011
  ThtBitmapImage = class(ThtImage)
  private
    Bitmap: TBitmap;
    OwnsBitmap: Boolean;
  protected
    function GetBitmap: TBitmap; override;
    function GetImageHeight: Integer; override;
    function GetImageWidth: Integer; override;
  public
    constructor Create(AImage: TBitmap; Tr: ThtImageTransparency; AOwnsBitmap: Boolean = True); overload;
    constructor Create(AImage: TBitmap; Tr: ThtImageTransparency; Color: TColor; AOwnsBitmap: Boolean = True); overload;
    destructor Destroy; override;
    procedure DrawUnstretched(Canvas: TCanvas; X, Y, W, H, SrcX, SrcY: Integer; FillBackground: Boolean); override;
    procedure PrintUnstretched(Canvas: TCanvas; X, Y, W, H, SrcX, SrcY: Integer; FillBackground: Boolean); override;
  end;

  //BG, 09.04.2011
  ThtGifImage = class(ThtImage)
  private
    FGif: TGifImage;
  protected
    function GetBitmap: TBitmap; override;
    function GetImageHeight: Integer; override;
    function GetImageWidth: Integer; override;
    function GetAnimate: Boolean; override;
    procedure SetAnimate(const Value: Boolean); override;
  public
    constructor Create(AImage: TGifImage); overload;
    destructor Destroy; override;
    function Clone: ThtImage; override;
    function IsAnimated: Boolean; override;
    procedure Draw(Canvas: TCanvas; X, Y, W, H: Integer); override;
    property Gif: TGifImage read FGif;
  end;

//------------------------------------------------------------------------------
// ThtGraphicImage: support for all TGraphics without own TBitmap, e.g. PNG and JPEG
//------------------------------------------------------------------------------

  //BG, 09.04.2011
  ThtGraphicImage = class(ThtImage)
  private
    FGraphic: TGraphic;
    FImage: ThtBitmapImage;
    procedure Construct;
  protected
    function GetBitmap: TBitmap; override;
    function GetGraphic: TGraphic; override;
    function GetImageHeight: Integer; override;
    function GetImageWidth: Integer; override;
  public
    constructor Create(AGraphic: TGraphic); overload;
    destructor Destroy; override;
  end;

//------------------------------------------------------------------------------
// ThtImageLoader is the base class for image loaders, that the global function
// LoadImageFromStream() uses to load images of various kinds.
//
// HtmlViewer components use LoadImageFromStream() to load images.
//
// You may derive your own image loader from this class to support further
// image file formats. Your loader must load the images into a derivate of
// the ThtImage declared above.
//------------------------------------------------------------------------------

type
  //BG, 24.08.2015:
  ThtImageLoader = class
  private
    FSupportedKinds: TStringList;
    FSupportedExts: TStringList;
  protected
    // AddSupportedKinds adds one kind with a comma separated list of file extensions
    // e.g.: AddSupportedKinds('Bitmaps', '*.bmp,*.dib')
    procedure AddSupportedKinds(const KindName, Extensions: string); overload;

    // AddSupportedKinds() adds all supported kinds using the above AddSupportedKinds().
    procedure AddSupportedKinds; overload; virtual;
  public
    constructor Create; virtual;
    destructor Destroy; override;

    function LoadGraphicFromStream(Stream: TStream; Transparent: ThtImageTransparency): TGraphic; virtual;
    function LoadImageFromStream(Stream: TStream; Transparent: ThtImageTransparency): ThtImage; virtual;
    // Filter returns a file dialog filter compliant string of supported image types
    function GetFilter(const AllKinds: string): string;
  end;

// SetImageLoader() sets a global image loader.
// The loader will be freed during finalization or by setting another loader.
procedure SetImageLoader(AImageLoader: ThtImageLoader);

// GetImageLoader() gets the global image loader. If no image loader has been
// set yet, a ThtImageLoader is created.
function GetImageLoader(): ThtImageLoader;

// LoadImageFromStream() tries to load an image from stream using the currently
// set global image loader.
//
// The HtmlViewer components use LoadImageFromStream() to load images from streams.
function LoadImageFromStream(Stream: TStream; Transparent: ThtImageTransparency): ThtImage;

//------------------------------------------------------------------------------
// image methods
//------------------------------------------------------------------------------

function EnlargeImage(Image: TBitmap; W, H: Integer): TBitmap;

procedure PrintBitmap(Canvas: TCanvas; X, Y, W, H: Integer; Bitmap: TBitmap);
procedure DrawBackground(ACanvas: TCanvas; ARect: TRect; XStart, YStart, XLast, YLast: Integer;
  Image: ThtImage; BW, BH: Integer; BGColor: TColor);
{draw the background color and any tiled images on it}
{ARect, the cliprect, drawing outside this will not show but images may overhang
 XStart, YStart are first image position already calculated for the cliprect and parameters.
 XLast, YLast   Tiling stops here.
 BW, BH  bitmap dimensions.
}

//------------------------------------------------------------------------------

var
  DefImage: ThtBitmapImage;
  ErrorImage: ThtBitmapImage;

implementation

var
  ImageLoader: ThtImageLoader;

{ Try to recognize image type by reading the image header at Stream position.
  Return image type or itNone if not recognized.

  Do not reset stream position when done; this is left to the caller
  which knows better how to interpret the results. }
type
  ThtImageFormat = (itNone, itBmp, itIco, itCur, itGif, itPng, itJpg, itTiff, itMeta);

function KindOfImage(const Stream: TStream): ThtImageFormat;
type
  THeaderRec = record
    case Integer of
      0: (c: Cardinal);
      1: (w: Word);
      2: (EMF: record
          Type_: Cardinal;
          Size: Cardinal;
          Bounds: array[0..15] of Byte;
          Frame: array[0..15] of Byte;
          RecordSignature: Cardinal;
        end);
      3: (WMF: record
          Type_: Word;
          HeaderSize: Word;
          Version: Word;
        end);
      4: (TIFF: record
          ID: Word;
          Version: Word;
        end);
    end;
var
  Header: THeaderRec;
  n: Integer;
begin
  Assert(Assigned(Stream));

  n := Stream.Read(Header, SizeOf(Header));
  if n >= SizeOf(Header.c) then
  begin

    case Header.c of
      $00000001:
        { Windows Enhanced Metafile Specs & Info:
          * https://msdn.microsoft.com/en-us/library/cc230635.aspx }
        if (n >= SizeOf (Header.Emf)) and (Header.EMF.RecordSignature = $464D4520) then
        begin
          Result := itMeta;
          Exit;
        end;

      $00010000: begin Result := itIco ; Exit; end;
      $00020000: begin Result := itCur ; Exit; end;
      $002A4949: begin Result := itTiff; Exit; end; // .TIFF little endian (II - Intel).
      $2A004D4D: begin Result := itTiff; Exit; end; // .TIFF big endian (MM - Motorola).
      $38464947: begin Result := itGif ; Exit; end;
      $474E5089: begin Result := itPng ; Exit; end;

      { Windows Metafile with WmfPlaceableFileHeader
        * https://msdn.microsoft.com/en-us/library/windows/desktop/ms534075%28v=vs.85%29.aspx }
      $9AC6CDD7: begin Result := itMeta; Exit; end;
    end;

    case Header.w of
      $0001, $0002:
        { Windows Metafile Specs & Info:
          * https://msdn.microsoft.com/en-us/library/cc250418.aspx
          * https://www.symantec.com/avcenter/reference/inside.the.windows.meta.file.format.pdf

          NOTICE: with NoGDIPlus defined Vcl.Graphics.TMetaFile should handle this kind of stream
            but since Delphi 4 it does not recognize WMF metafiles without a WmfPlaceableFileHeader
            which starts with magic number $9AC6CDD7 and is detected in the case above.
        }
        if (n >= SizeOf(Header.WMF)) and
          (Header.Wmf.HeaderSize = 9) then
            case Header.Wmf.Version of
              $0100, $0300:
                begin
                  Result := itMeta;
                  Exit;
                end;
            end;

      $4D42: begin Result := itBmp; Exit; end;
      $D8FF: begin Result := itJpg; Exit; end;
    end;
  end;

  Result := itNone;
end;

{ Makes the pixels of a color transparent. Without a color it is that of the lower left pixel. }
procedure MakeTransparent(Image: TBitmap; ColorValid: Boolean; AColor: TColor);
type
  PPixels = ^TPixels;
  TPixels = array[0..MaxInt div 8] of LongWord;
var
  X, Y: Integer;
  Row: PPixels;
  Color: LongWord;
begin
  if (Image.Width = 0) or (Image.Height = 0) then
    Exit;
  Image.PixelFormat := pf32bit;
  if ColorValid then
  begin
    AColor := ColorToRGB(AColor);
    Color := LongWord(GetRValue(AColor)) shl 16 or LongWord(GetGValue(AColor)) shl 8 or GetBValue(AColor);
  end
  else
    Color := PPixels(Image.ScanLine[Image.Height - 1])^[0] and $FFFFFF;
  for Y := 0 to Image.Height - 1 do
  begin
    Row := Image.ScanLine[Y];
    for X := 0 to Image.Width - 1 do
      if Row^[X] and $FFFFFF = Color then
        Row^[X] := 0
      else if Image.AlphaFormat = afIgnored then
        Row^[X] := Row^[X] or $FF000000;
  end;
  Image.AlphaFormat := afDefined;
end;

//-- BG ---------------------------------------------------------- 24.08.2015 --
procedure SetImageLoader(AImageLoader: ThtImageLoader);
begin
  if ImageLoader <> AImageLoader then
  begin
    ImageLoader.Free;
    ImageLoader := AImageLoader;
  end;
end;

//-- BG ---------------------------------------------------------- 24.08.2015 --
function GetImageLoader(): ThtImageLoader;
begin
  if ImageLoader = nil then
    ImageLoader := ThtImageLoader.Create;
  Result := ImageLoader;
end;

//-- BG ---------------------------------------------------------- 24.08.2015 --
function LoadImageFromStream(Stream: TStream; Transparent: ThtImageTransparency): ThtImage;
begin
  Result := GetImageLoader.LoadImageFromStream(Stream, Transparent);
end;

//-- BG ---------------------------------------------------------- 24.08.2015 --
procedure ThtImageLoader.AddSupportedKinds(const KindName, Extensions: string);
var
  I: Integer;
  Exts, SupportedExts: TStringList;
begin
  Exts := TStringList.Create;
  try
    Exts.CommaText := Extensions;

    for I := 0 to Exts.Count - 1 do
    begin
      if FSupportedExts.IndexOf(Exts[I]) < 0 then
        FSupportedExts.Add(Exts[I]);
    end;

    I := FSupportedKinds.IndexOf(KindName);
    if I >= 0 then
    begin
      SupportedExts := TStringList(FSupportedKinds.Objects[I]);
      for I := 0 to Exts.Count - 1 do
      begin
        if SupportedExts.IndexOf(Exts[I]) < 0 then
          SupportedExts.Add(Exts[I]);
      end;
    end
    else
    begin
      // new entry
      FSupportedKinds.AddObject(KindName, Exts);
      Exts := nil;
    end;
  finally
    Exts.Free;
  end;
end;

//-- BG ---------------------------------------------------------- 24.08.2015 --
procedure ThtImageLoader.AddSupportedKinds;
begin

  AddSupportedKinds('Bitmaps', 'bmp');
  AddSupportedKinds('Graphics Interchange Format', 'gif');
  AddSupportedKinds('JPEG', 'jpg,jpeg');
  AddSupportedKinds('Portable Network Graphics', 'png');
  AddSupportedKinds('Icons', 'ico');
end;

//-- BG ---------------------------------------------------------- 24.08.2015 --
constructor ThtImageLoader.Create;
begin
  inherited;
  FSupportedKinds := TStringList.Create;
  FSupportedExts := TStringList.Create;
  AddSupportedKinds;
end;

//-- BG ---------------------------------------------------------- 24.08.2015 --
destructor ThtImageLoader.Destroy;
var
  I: Integer;
begin
  FSupportedExts.Free;
  for i := 0 to FSupportedKinds.Count - 1 do
    FSupportedKinds.Objects[I].Free;
  FSupportedKinds.Free;
  inherited;
end;

//-- BG ---------------------------------------------------------- 24.08.2015 --
function ThtImageLoader.GetFilter(const AllKinds: string): string;
var
  Files: TStringList;
  Filters: TStringList;

  procedure AddFilter(const Name: string; Exts: TStrings);
  var
    I: Integer;
  begin
    Files.Clear;
    for I := 0 to Exts.Count - 1 do
      Files.Add('*.' + Exts[I]);
    Files.Delimiter := ',';
    Filters.Add( Name + ' (' + Files.DelimitedText + ')' );
    Files.Delimiter := ';';
    Filters.Add( Files.DelimitedText );
  end;

var
  I: Integer;

begin
  Filters := TStringList.Create;
  Files := TStringList.Create;
{$ifdef HasStrictDelimiter}
  Files.StrictDelimiter := True;
{$endif}
  try
    if Length(AllKinds) > 0 then
      AddFilter( AllKinds, FSupportedExts );

    for I := 0 to FSupportedKinds.Count - 1 do
      AddFilter( FSupportedKinds[I], TStringList(FSupportedKinds.Objects[I]) );

    Filters.Delimiter := '|';
{$ifdef HasStrictDelimiter}
    Filters.StrictDelimiter := True;
    Result := Filters.DelimitedText;
{$else}
    SetLength(Result, 0);
    for I := 0 to Filters.Count - 1 do
      Result := Result + Filters[I] + '|';
    SetLength(Result, Length(Result) - 1);
{$endif}

  finally
    Files.Free;
    Filters.Free;
  end;
end;

//-- BG ---------------------------------------------------------- 26.08.2015 --
function ThtImageLoader.LoadGraphicFromStream(Stream: TStream; Transparent: ThtImageTransparency): TGraphic;
var
  ImageFormat: ThtImageFormat;
begin
  Result := nil;
  if not Assigned(Stream) then
    Exit;

  try
    Stream.Seek(0, soFromBeginning); // Seek is faster than Position.
    ImageFormat := KindOfImage(Stream);
    if ImageFormat = itNone then
      Exit;

    Stream.Seek(0, soFromBeginning); // Seek is faster than Position.

    if Result = nil then
      case ImageFormat of
        itCur,
        itIco:  Result := TIcon.Create;
        itBmp:  Result := TBitmap.Create;
        itGif:  Result := TGifImage.Create;
        itJpg:  Result := TJPEGImage.Create;
        itPng:  Result := TPngImage.Create;
      end;

    if Result <> nil then
      Result.LoadFromStream(Stream);

  except
    FreeAndNil(Result);
  end;
end;

//-- BG ---------------------------------------------------------- 26.09.2010 --
function ThtImageLoader.LoadImageFromStream(Stream: TStream; Transparent: ThtImageTransparency): ThtImage;
// extracted from ThtDocument.GetTheBitmap(), ThtDocument.InsertImage(), and ThtDocument.ReplaceImage()
var
  Graphic: TGraphic;
  Gif: TGifImage;
begin
  Result := nil;
  Graphic := LoadGraphicFromStream(Stream, Transparent);
  if (Graphic = nil) or Graphic.Empty then
    Graphic.Free
  else if Graphic is TGifImage then
  begin
    Gif := TGifImage(Graphic);
    if Gif.IsAnimated then
      Result := ThtGifImage.Create(Gif)
    else
      Result := ThtBitmapImage.Create(Gif, itrIntrinsic);
  end
  else if Graphic is TBitmap then
    // only the color of a corner can make a bitmap file transparent
    if Transparent = itrLLCorner then
      Result := ThtBitmapImage.Create(TBitmap(Graphic), itrLLCorner, clNone)
    else
      Result := ThtBitmapImage.Create(TBitmap(Graphic), itrNone)
  else
    Result := ThtGraphicImage.Create(Graphic);
end;

{----------------DrawBackground}

procedure DrawBackground(ACanvas: TCanvas; ARect: TRect; XStart, YStart, XLast, YLast: Integer;
  Image: ThtImage; BW, BH: Integer; BGColor: TColor);
{draw the background color and any tiled images on it}
{ARect, the cliprect, drawing outside this will not show but images may overhang
 XStart, YStart are first image position already calculated for the cliprect and parameters.
 XLast, YLast   Tiling stops here.
 BW, BH  bitmap dimensions.
}
begin
  if ACanvas.Context <> nil then
  begin
    ACanvas.Brush.Color := BGColor;
    ACanvas.FillRect(ARect); {background color}
    if Image <> nil then {tile the animated gif}
      Image.DrawTiled(ACanvas, XStart, YStart, XLast, YLast, BW, BH);
  end;
end;

function EnlargeImage(Image: TBitmap; W, H: Integer): TBitmap;
{enlarge 1 pixel images for tiling.  Returns a TBitmap regardless of Image type}
begin
  Result := ThtBitmap.Create;
  Result.PixelFormat := pf32bit;
  Result.AlphaFormat := afDefined;
  Result.SetSize(Image.Width, Image.Height);
  if Image.Width = 1 then
    Result.Width := Min(100, W);
  if Image.Height = 1 then
    Result.Height := Min(100, H);
  Result.Canvas.StretchDraw(Rect(0, 0, Result.Width, Result.Height), Image);
end;

{----------------PrintBitmap}

procedure PrintBitmap(Canvas: TCanvas; X, Y, W, H: Integer; Bitmap: TBitmap);
{Y relative to top of display here}
begin
  if Bitmap <> nil then
    Canvas.StretchDraw(Rect(X, Y, X + W, Y + H), Bitmap);
end;

{ ThtImage }

//-- BG ---------------------------------------------------------- 02.09.2015 --
function ThtImage.Clone: ThtImage;
begin
  // currently only animated images need to be cloneable!
  Result := nil;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
constructor ThtImage.Create(Tr: ThtImageTransparency);
begin
  inherited Create;
  Transp := Tr;
end;

//-- BG ---------------------------------------------------------- 31.08.2015 --
procedure ThtImage.Draw(Canvas: TCanvas; X, Y, W, H: Integer);
begin
  if Graphic <> nil then
    Canvas.StretchDraw(Rect(X, Y, X + W, Y + H), Graphic);
end;

//-- BG ---------------------------------------------------------- 06.09.2015 --
procedure ThtImage.DrawUnstretched(Canvas: TCanvas; X, Y, W, H, SrcX, SrcY: Integer; FillBackground: Boolean);
begin
  //TODO -oBG, 06.09.2015: draw any kind of image unstretched
end;

//-- BG ---------------------------------------------------------- 06.09.2015 --
function ThtImage.EnlargeBitmap(Bitmap: TBitmap; W, H: Integer): TBitmap;
begin
  if Bitmap = nil then
    Result := nil
  else
    Result := HtmlImages.EnlargeImage(Bitmap, W, H);
end;

//-- BG ---------------------------------------------------------- 06.09.2015 --
function ThtImage.EnlargeImage(W, H: Integer): ThtImage;
begin
  Result := ThtBitmapImage.Create(EnlargeBitmap(Bitmap, W, H), Transp);
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
procedure ThtImage.DrawTiled(Canvas: TCanvas; XStart, YStart, XEnd, YEnd, W, H: Integer);
var
  X, Y: Integer;
begin
  Y := YStart;
  while Y < YEnd do
  begin
    X := XStart;
    while X < XEnd do
    begin
      Draw(Canvas, X, Y, W, H);
      Inc(X, W);
    end;
    Inc(Y, H);
  end;
end;

//-- BG ---------------------------------------------------------- 02.09.2015 --
function ThtImage.GetAnimate: Boolean;
begin
  Result := False;
end;

//-- BG ---------------------------------------------------------- 10.04.2011 --
function ThtImage.GetGraphic: TGraphic;
begin
  Result := GetBitmap;
end;

//-- BG ---------------------------------------------------------- 02.09.2015 --
function ThtImage.IsAnimated: Boolean;
begin
  Result := False;
end;

//-- BG ---------------------------------------------------------- 31.08.2015 --
procedure ThtImage.Print(Canvas: TCanvas; X, Y, W, H: Integer; BgColor: TColor);
begin
  if Graphic <> nil then
    Canvas.StretchDraw(Rect(X, Y, X + W, Y + H), Graphic);
end;

//-- BG ---------------------------------------------------------- 10.04.2011 --
procedure ThtImage.PrintTiled(Canvas: TCanvas; XStart, YStart, XEnd, YEnd, W, H: Integer; BgColor: TColor);
var
  X, Y: Integer;
begin
  Y := YStart;
  while Y < YEnd do
  begin
    X := XStart;
    while X < XEnd do
    begin
      Print(Canvas, X, Y, W, H, BgColor);
      Inc(X, W);
    end;
    Inc(Y, H);
  end;
end;

//-- BG ---------------------------------------------------------- 06.09.2015 --
procedure ThtImage.PrintUnstretched(Canvas: TCanvas; X, Y, W, H, SrcX, SrcY: Integer; FillBackground: Boolean);
begin
  if Graphic <> nil then
    Canvas.Draw(X, Y, Graphic);
end;

//-- BG ---------------------------------------------------------- 02.09.2015 --
procedure ThtImage.SetAnimate(const Value: Boolean);
begin
  // do nothing as base class is not animated
end;

//-- BG ---------------------------------------------------------- 06.09.2015 --
procedure ThtImage.TileImage(PRec: PtPositionRec; DstW, DstH: Integer; var TiledImage: ThtImage);
{EnlargeImage returns a ThtBitmapImage in TiledImage regardless of Self type.  Descendants may return other types}

  procedure Enlarge(W, H: Integer);
  var
    LargerImage: ThtImage;
  begin
    LargerImage := EnlargeImage(W + 1, H + 1);
    try
      LargerImage.TileImage(PRec, DstW, DstH, TiledImage);
    finally
      LargerImage.Free;
    end;
  end;

var
  OW, OH, IW, IH: Integer;
  X, XX, Y, X2, Y2: Integer;

  procedure ValidateTiledImage;
  var
    TiledBitmap: TBitmap;
  begin
    {TiledImage becomes a ThtBitmapImage. One of an earlier size is of no use.}
    FreeAndNil(TiledImage);
    TiledBitmap := ThtBitmap.Create;
    TiledBitmap.PixelFormat := pf32bit;
    TiledBitmap.AlphaFormat := afDefined;
    TiledBitmap.SetSize(IW, IH);
    TiledImage := ThtBitmapImage.Create(TiledBitmap, Transp);
  end;

  procedure Tile;
  begin
    repeat {tile BGImage in the bitmap}
      XX := X;
      repeat
        TiledImage.Bitmap.Canvas.Draw(XX, Y, Graphic);
        Inc(XX, OW);
      until XX >= X2;
      Inc(Y, OH);
    until Y >= Y2;
  end;

begin
  IW := DstW;
  IH := DstH;
  OW := Width;
  OH := Height;

  if (IW = 0) or (IH = 0) then
  begin
    FreeAndNil(TiledImage);
  end
  else if (OW = 1) or (OH = 1) then
  begin
    {in case a 1 pixel bitmap is being tiled}
    Enlarge(IW, IH);
  end
  else
  begin
    {compute the location and tiling of BGImage in the background}
    with PRec.X do
    begin
      X := GetPositionInRange(PosType, Value, IW - OW);
      AdjustForTiling(RepeatD, 0, IW, OW, X, X2);
    end;
    with PRec.Y do
    begin
      Y := GetPositionInRange(PosType, Value, IH - OH);
      AdjustForTiling(RepeatD, 0, IH, OH, Y, Y2);
    end;

    ValidateTiledImage;
    Tile;
  end;
end;

{ ThtBitmapImage }

//-- BG ---------------------------------------------------------- 09.04.2011 --
constructor ThtBitmapImage.Create(AImage: TBitmap; Tr: ThtImageTransparency; AOwnsBitmap: Boolean);
begin
  if AImage = nil then
    raise EInvalidGraphic.Create('ThtBitmapImage requires an image');
  inherited Create(Tr);
  Bitmap := AImage;
  OwnsBitmap := AOwnsBitmap;
end;

//-- BG ---------------------------------------------------------- 10.01.2015 --
constructor ThtBitmapImage.Create(AImage: TBitmap; Tr: ThtImageTransparency; Color: TColor; AOwnsBitmap: Boolean);
begin
  if AImage = nil then
    raise EInvalidGraphic.Create('ThtBitmapImage requires an image');
  Create(AImage, Tr, AOwnsBitmap);
  if Transp <> itrNone then
  begin
    { The bitmap of someone else stays as it is. }
    if not OwnsBitmap then
    begin
      Bitmap := ThtBitmap.Create;
      Bitmap.Assign(AImage);
      OwnsBitmap := True;
    end;
    MakeTransparent(Bitmap, Transp = itrIntrinsic, Color);
  end;
end;

destructor ThtBitmapImage.Destroy;
begin
  if OwnsBitmap then
    Bitmap.Free;
  inherited;
end;

//-- BG ---------------------------------------------------------- 06.09.2015 --
procedure ThtBitmapImage.DrawUnstretched(Canvas: TCanvas; X, Y, W, H, SrcX, SrcY: Integer; FillBackground: Boolean);
begin
  if Bitmap = nil then
    Exit;
  if FillBackground then
    Canvas.FillRect(Rect(X, Y, X + W, Y + H));
  W := Min(W, Bitmap.Width - SrcX);
  H := Min(H, Bitmap.Height - SrcY);
  if (W > 0) and (H > 0) then
    Canvas.CopyRect(Rect(X, Y, X + W, Y + H), Bitmap.Canvas, Rect(SrcX, SrcY, SrcX + W, SrcY + H));
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
function ThtBitmapImage.GetBitmap: TBitmap;
begin
  Result := Bitmap;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
function ThtBitmapImage.GetImageHeight: Integer;
begin
  if Bitmap <> nil then
    Result := Bitmap.Height
  else
    Result := 0;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
function ThtBitmapImage.GetImageWidth: Integer;
begin
  if Bitmap <> nil then
    Result := Bitmap.Width
  else
    Result := 0;
end;

//-- BG ---------------------------------------------------------- 06.09.2015 --
procedure ThtBitmapImage.PrintUnstretched(Canvas: TCanvas; X, Y, W, H, SrcX, SrcY: Integer; FillBackground: Boolean);
begin
  DrawUnstretched(Canvas, X, Y, W, H, SrcX, SrcY, FillBackground);
end;

{ ThtGifImage }

//-- BG ---------------------------------------------------------- 11.04.2011 --
function ThtGifImage.Clone: ThtImage;
begin
  Result := ThtGifImage.Create(TGIFImage.CreateCopy(Gif));
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
constructor ThtGifImage.Create(AImage: TGifImage);
begin
  inherited Create(itrIntrinsic);
  FGif := AImage;
end;

//-- BG ---------------------------------------------------------- 10.04.2011 --
destructor ThtGifImage.Destroy;
begin
  FGif.Free;
  inherited;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
procedure ThtGifImage.Draw(Canvas: TCanvas; X, Y, W, H: Integer);
begin
  Gif.ShowIt := True; // animate it
  Canvas.StretchDraw(Rect(X, Y, X + W, Y + H), Gif);
end;

//-- BG ---------------------------------------------------------- 02.09.2015 --
function ThtGifImage.GetAnimate: Boolean;
begin
  Result := Gif.Animate;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
function ThtGifImage.GetBitmap: TBitmap;
begin
  Result := Gif;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
function ThtGifImage.GetImageHeight: Integer;
begin
  Result := Gif.Height;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
function ThtGifImage.GetImageWidth: Integer;
begin
  Result := Gif.Width;
end;

//-- BG ---------------------------------------------------------- 02.09.2015 --
function ThtGifImage.IsAnimated: Boolean;
begin
  Result := Gif.IsAnimated;
end;

//-- BG ---------------------------------------------------------- 02.09.2015 --
procedure ThtGifImage.SetAnimate(const Value: Boolean);
begin
  Gif.Animate := Value;
end;

{ ThtGraphicImage }

//-- BG ---------------------------------------------------------- 09.04.2011 --
constructor ThtGraphicImage.Create(AGraphic: TGraphic);
begin
  inherited Create(itrIntrinsic);
  FGraphic := AGraphic;
end;

//-- BG ---------------------------------------------------------- 10.04.2011 --
destructor ThtGraphicImage.Destroy;
begin
  FImage.Free;
  FGraphic.Free;
  inherited;
end;

procedure ThtGraphicImage.Construct;
var
  FBitmap: TBitmap;
begin
  if not Assigned(FImage) then
  begin
    FBitmap := ThtBitmap.Create;
    FBitmap.PixelFormat := pf32bit;
    FBitmap.AlphaFormat := afDefined;
    FBitmap.SetSize(Width, Height);
    FBitmap.Canvas.Draw(0, 0, FGraphic);
    FImage := ThtBitmapImage.Create(FBitmap, itrIntrinsic);
  end;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
function ThtGraphicImage.GetBitmap: TBitmap;
begin
  Construct;
  Result := FImage.Bitmap;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
function ThtGraphicImage.GetGraphic: TGraphic;
begin
  Result := FGraphic;
end;

function ThtGraphicImage.GetImageHeight: Integer;
begin
  Result := FGraphic.Height;
end;

//-- BG ---------------------------------------------------------- 09.04.2011 --
function ThtGraphicImage.GetImageWidth: Integer;
begin
  Result := FGraphic.Width;
end;

{ ThtImageCache }

//------------------------------------------------------------------------------
constructor ThtImageCache.Create;
begin
  inherited Create;
end;

//------------------------------------------------------------------------------
destructor ThtImageCache.Destroy;
begin
  inherited Destroy;
end;

//------------------------------------------------------------------------------
function ThtImageCache.AddObject(const S: ThtString; AObject: ThtImage): Integer;
begin
  Result := inherited AddObject(S, AObject);
end;

//-- BG ---------------------------------------------------------- 11.04.2011 --
function ThtImageCache.GetImage(I: Integer): ThtImage;
begin
    Result := ThtImage(inherited GetCachable(I));
end;

//-- BG ---------------------------------------------------------- 19.08.2011 --
procedure ThtImageCache.InsertImage(Index: Integer; const S: ThtString; AObject: ThtImage);
begin
  InsertItem(Index, S, AObject);
end;

{ ThtBitmapToInsert }

constructor ThtBitmapToInsert.Create(AImage: TBitmap; ATransp: ThtImageTransparency; AColor: TColor; AOwnsBitmap: Boolean);
begin
  Bitmap     := AImage;
  Color      := AColor;
  Transp     := ATransp;
  OwnsBitmap := AOwnsBitmap;
end;

{ ThtImageList }

{$ifdef UseGenerics}
{$else}
//-- BG ---------------------------------------------------------- 06.10.2016 --
function ThtImageList.Get(Index: Integer): ThtImage;
begin
  Result := inherited Get(Index);
end;
{$endif}

{ A sheet of paper with a folded corner stands for a picture that is not there yet, and a red
  cross for one that could not be loaded. }
function Sign(const Rows: array of string): ThtBitmapImage;
type
  PPixels = ^TPixels;
  TPixels = array[0..15] of LongWord;
var
  Bitmap: ThtBitmap;
  X, Y: Integer;
  Row: PPixels;
begin
  Bitmap := ThtBitmap.Create;
  Bitmap.PixelFormat := pf32bit;
  Bitmap.AlphaFormat := afDefined;
  Bitmap.SetSize(16, 16);
  for Y := 0 to 15 do
  begin
    Row := Bitmap.ScanLine[Y];
    for X := 0 to 15 do
      case Rows[Y][X + 1] of
        '#': Row^[X] := $FF808080;
        '.': Row^[X] := $FFFFFFFF;
        'x': Row^[X] := $FFD03030;
      else
        Row^[X] := 0;
      end;
  end;
  Result := ThtBitmapImage.Create(Bitmap, itrIntrinsic);
end;

initialization
  DefImage := Sign([
    '                ',
    '  #########     ',
    '  #.......##    ',
    '  #.......#.#   ',
    '  #.......####  ',
    '  #..........#  ',
    '  #..........#  ',
    '  #..........#  ',
    '  #..........#  ',
    '  #..........#  ',
    '  #..........#  ',
    '  #..........#  ',
    '  #..........#  ',
    '  #..........#  ',
    '  ############  ',
    '                ']);
  ErrorImage := Sign([
    '                ',
    ' ############## ',
    ' #............# ',
    ' #............# ',
    ' #..xx....xx..# ',
    ' #..xxx..xxx..# ',
    ' #...xxxxxx...# ',
    ' #....xxxx....# ',
    ' #....xxxx....# ',
    ' #...xxxxxx...# ',
    ' #..xxx..xxx..# ',
    ' #..xx....xx..# ',
    ' #............# ',
    ' #............# ',
    ' ############## ',
    '                ']);

finalization
  ImageLoader.Free;
  ErrorImage.Free;
  DefImage.Free;
end.
