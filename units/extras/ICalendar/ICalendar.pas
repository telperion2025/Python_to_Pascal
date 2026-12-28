unit ICalendar;

{ ICalendar - Free Pascal port of icalendar: calendar files (.ics), as Google
  Calendar, Outlook, Apple's Calendar and Thunderbird write and read them.

  Translated from icalendar 7.3.3, BSD-2-Clause license; see
  LICENSE-icalendar.txt and NOTICE.md. The units beside this one:

    ICalAlarms   icalendar.alarms: when the alarms of an event go off
    ICalZones    icalendar.timezone: which time zone a TZID means

  Read a file:

    Calendar := ICalendar.LoadCalendar('team.ics');
    try
      for Event in Calendar.Events do
        WriteLn(ICalendar.WhenText(Event.Start), '  ', Event.Summary);
    finally
      Calendar.Free;
    end;

  Write one:

    Calendar := TCalendarFile.CreateNew('Team', 'Example Ltd');
    Event := TCalEvent.CreateNew;
    Event.Summary := 'Planning';
    Event.Start := ICalendar.At(2027, 1, 4, 10, 0, 'Europe/London');
    Event.Duration := DateTimeX.TimedeltaMake(0, 3600);
    Event.Add('RRULE', 'FREQ=WEEKLY;COUNT=10');
    Calendar.AddComponent(Event);
    Calendar.AddMissingTimezones;
    Calendar.SaveToFile('team.ics');

  A calendar is a tree of components (TCalComponent), each with properties by
  name. The common properties are properties of the Pascal classes too; all
  others are reached by name, with Add, Get, GetAll and Remove. A component
  owns its values and the components in it, and frees them.

  As in Python, a wrong line inside an event does not stop the reading: the
  property becomes a TCalBroken with its text, and Errors says what was wrong.
  Elsewhere it raises EInvalidCalendar, unless the name begins with X-.

  Adaptations:
    - Calendar.from_ical is ParseCalendar, for a file with several calendars
      ParseAll, and Parse for a text with any other component. new() is the
      constructor CreateNew, after which the properties are set.
    - A date, a datetime, a time, a timedelta and a period are all of the type
      TCalWhen. A TDateTimeTz, TDateRec or TTimedelta can be assigned to one.
      None is Nothing, a TCalWhen of the kind cwNone; setting it removes the
      property. For texts, '' does that.
    - Where Python has two attributes whose names differ only by case, the
      upper case one is DtStart, DtEnd, DurationField, UtcField('CREATED'),
      and end is Finish, as End is a word of Pascal.
    - STATUS, CLASS, TRANSP and BUSYTYPE are texts. Python raises an error
      when it reads one that the standard does not have.
    - PRODID names this library, unless CreateNew is given an organization.
    - Get gives the first value of a property that occurs several times,
      Python a list. Instead of decoded() there are the classes of values.
    - CATEGORIES;VALUE=TEXT:a,b is read as two categories; Python makes one
      text of the list.
    - AddMissingTimezones adds the zones in the order of their names; in
      Python it differs from run to run.
    - An RDATE made of periods gets VALUE=PERIOD and its TZID, and a TRIGGER
      made of a time gets VALUE=DATE-TIME, as RFC 5545 wants it. Python
      writes neither, so the periods lose their time zone.
    - The name of a component is escaped once; Python does it twice.
    - Where Python fails with a TypeError because a property is there twice,
      there is an EInvalidCalendar, or the first one counts.
  Additions:
    - Recurrence: all dates of a component that repeats, as a TRRuleSet of the
      unit RRule.
    - LoadCalendar and SaveToFile.
  Not here:
    - jCal (to_jcal, from_jcal, to_json), lazy parsing, get_transitions of a
      time zone (only pytz needs it) and the command line program.
  Down-port seams:
    - exceptions -> error codes (raise sites are marked)
    - operators := -> the functions they are made of }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, DateTimeX, DateTimeTz, RRule;

const
  { config.MAX_ALARM_REPEAT }
  cMaxAlarmRepeat = 10000;

type
  { ValueError in Python }
  ECalendarError = class(EArgumentException);
  EInvalidCalendar = class(ECalendarError);
  { a property that could not be read is used }
  EBrokenProperty = class(EInvalidCalendar);
  { something is missing to answer a question }
  EIncompleteComponent = class(ECalendarError);

  TCalWhenKind = (cwNone, cwDate, cwDateTime, cwTime, cwDuration, cwPeriod);
  TCalWhenKinds = set of TCalWhenKind;

  TCalWhen = record
    Kind: TCalWhenKind;
    { the date, the datetime, the time of day, or the start of a period }
    DT: TDateTimeTz;
    { the end of a period }
    Finish: TDateTimeTz;
    { the duration, also that of a period }
    Duration: TTimedelta;
    { the period is written with its duration }
    ByDuration: Boolean;
  end;
  TCalWhenArray = array of TCalWhen;

  { the types of values, as TypesFactory has them }
  TCalType = (ctBinary, ctBoolean, ctCalAddress, ctDate, ctDateTime,
    ctDuration, ctFloat, ctInteger, ctPeriod, ctRecur, ctText, ctTime, ctUri,
    ctUtcOffset, ctGeo, ctInline, ctDateTimeList, ctCategories, ctAdr, ctN,
    ctOrg, ctUnknown, ctUid, ctXmlReference);

  { the parameters of a property, such as TZID; the case of names does not
    matter }
  TCalParameters = class
  private
    FNames: TStringArray;
    FValues: array of TStringArray;
    function IndexOf(const Name: string): Integer;
    function GetValue(const Name: string): string;
    procedure SetValue(const Name, Value: string);
  public
    function Has(const Name: string): Boolean;
    function Count: Integer;
    { in the order in which they were set }
    function Names: TStringArray;
    { a parameter may have several values }
    function GetList(const Name: string): TStringArray;
    procedure SetList(const Name: string; const Items: array of string);
    procedure Remove(const Name: string);
    procedure Clear;
    procedure Assign(Source: TCalParameters);
    function SameValue(const Name: string; Other: TCalParameters): Boolean;
    function ToICal(Sorted: Boolean = True): string;
    { reads NAME=value;NAME=value and forgets what was there }
    procedure FromICal(const S: string);
    { '' for one that is not there; several values are joined by commas }
    property Values[const Name: string]: string read GetValue write SetValue;
      default;
  end;

  { a value of a property }
  TCalValue = class
  private
    FType: TCalType;
    FParams: TCalParameters;
  protected
    { a new value with the same contents, without the parameters }
    function Duplicate: TCalValue; virtual; abstract;
  public
    constructor Create(AType: TCalType);
    destructor Destroy; override;
    { as it stands in a file, but not folded }
    function ToICal: string; virtual; abstract;
    { for people: without the escapes of the file }
    function Text: string; virtual;
    { == }
    function SameAs(Other: TCalValue): Boolean; virtual;
    function Clone: TCalValue;
    property ValueType: TCalType read FType;
    property Params: TCalParameters read FParams;
  end;
  TCalValueArray = array of TCalValue;

  { vText, vUid, vUri, vXmlReference, vInline and vUnknown }
  TCalText = class(TCalValue)
  private
    FValue: string;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(const AValue: string; AType: TCalType = ctText);
    function ToICal: string; override;
    function Text: string; override;
    function SameAs(Other: TCalValue): Boolean; override;
    property Value: string read FValue;
  end;

  { vBroken: a property that could not be read }
  TCalBroken = class(TCalText)
  private
    FExpectedType, FPropertyName, FParseError: string;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(const AValue, AExpectedType, APropertyName,
      AParseError: string);
    property ExpectedType: string read FExpectedType;
    property PropertyName: string read FPropertyName;
    property ParseError: string read FParseError;
  end;

  { vCalAddress: a person, or a room }
  TCalAddress = class(TCalText)
  private
    function GetParam(Index: Integer): string;
    procedure SetParam(Index: Integer; const AValue: string);
    function GetRsvp: Boolean;
    procedure SetRsvp(AValue: Boolean);
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(const Uri: string);
    { vCalAddress.new(): puts mailto: in front if it is not there }
    constructor CreateEmail(const Email: string;
      const ACommonName: string = '');
    { without mailto: }
    function Email: string;
    property CommonName: string index 0 read GetParam write SetParam;
    { INDIVIDUAL, GROUP, RESOURCE, ROOM or UNKNOWN }
    property CuType: string index 1 read GetParam write SetParam;
    { CHAIR, REQ-PARTICIPANT, OPT-PARTICIPANT or NON-PARTICIPANT }
    property Role: string index 2 read GetParam write SetParam;
    { NEEDS-ACTION, ACCEPTED, DECLINED, TENTATIVE, DELEGATED ... }
    property PartStat: string index 3 read GetParam write SetParam;
    property SentBy: string index 4 read GetParam write SetParam;
    property Dir: string index 5 read GetParam write SetParam;
    property Language: string index 6 read GetParam write SetParam;
    property DelegatedFrom: string index 7 read GetParam write SetParam;
    property DelegatedTo: string index 8 read GetParam write SetParam;
    { an answer is wanted }
    property Rsvp: Boolean read GetRsvp write SetRsvp;
  end;
  TCalAddressArray = array of TCalAddress;

  { vInt and vBoolean }
  TCalInteger = class(TCalValue)
  private
    FValue: Integer;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(AValue: Integer; AType: TCalType = ctInteger);
    function ToICal: string; override;
    function SameAs(Other: TCalValue): Boolean; override;
    property Value: Integer read FValue;
  end;

  TCalFloat = class(TCalValue)
  private
    FValue: Double;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(AValue: Double);
    function ToICal: string; override;
    function SameAs(Other: TCalValue): Boolean; override;
    property Value: Double read FValue;
  end;

  { vBinary, such as an attached file }
  TCalBinary = class(TCalValue)
  private
    FBytes: TByteArray;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(const ABytes: TByteArray);
    { in base 64 }
    function ToICal: string; override;
    property Bytes: TByteArray read FBytes;
  end;

  { vGeo: a place on earth, in degrees }
  TCalGeo = class(TCalValue)
  private
    FLatitude, FLongitude: Double;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(ALatitude, ALongitude: Double);
    function ToICal: string; override;
    property Latitude: Double read FLatitude;
    property Longitude: Double read FLongitude;
  end;

  { vAdr, vN and vOrg, with parts between semicolons, and vCategory, with
    commas }
  TCalFields = class(TCalValue)
  private
    FFields: TStringArray;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(const AFields: array of string; AType: TCalType);
    function ToICal: string; override;
    property Fields: TStringArray read FFields;
  end;

  { vDDDTypes, vPeriod and vTime }
  TCalDateValue = class(TCalValue)
  private
    FWhen: TCalWhen;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(const AWhen: TCalWhen; AType: TCalType = ctDateTime);
    function ToICal: string; override;
    function Text: string; override;
    { the parameters count too, but not TZID, VALUE and those with X- }
    function SameAs(Other: TCalValue): Boolean; override;
    property When: TCalWhen read FWhen;
  end;

  { vDDDLists: the dates of RDATE and EXDATE }
  TCalDateList = class(TCalValue)
  private
    FDates: TCalWhenArray;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(const ADates: array of TCalWhen);
    function ToICal: string; override;
    function SameAs(Other: TCalValue): Boolean; override;
    property Dates: TCalWhenArray read FDates;
  end;

  { vUTCOffset }
  TCalOffset = class(TCalValue)
  private
    FOffset: TTimedelta;
  protected
    function Duplicate: TCalValue; override;
  public
    constructor Create(const AOffset: TTimedelta);
    function ToICal: string; override;
    property Offset: TTimedelta read FOffset;
  end;

  { vRecur: a rule for dates that repeat }
  TCalRecur = class(TCalValue)
  private
    FNames, FItems: TStringArray;
    function GetPart(const Name: string): string;
    procedure Store(const Name, Value: string);
    procedure SetPart(const Name, Value: string);
    procedure SetUntil(const When: TCalWhen);
    function GetUntil: TCalWhen;
  protected
    function Duplicate: TCalValue; override;
  public
    { Rule is a text such as FREQ=DAILY;COUNT=10 }
    constructor Create(const Rule: string = '');
    function ToICal: string; override;
    function SameAs(Other: TCalValue): Boolean; override;
    function Has(const Name: string): Boolean;
    { such as Parts['BYDAY'] = 'MO,WE'; '' removes a part }
    property Parts[const Name: string]: string read GetPart write SetPart;
      default;
    property UntilWhen: TCalWhen read GetUntil write SetUntil;
  end;
  TCalRecurArray = array of TCalRecur;

  { Image: Uri or Data }
  TCalImage = record
    Uri: string;
    HasData: Boolean;
    Data: TByteArray;
    FmtType, AltRep, Display: string;
  end;
  TCalImageArray = array of TCalImage;

  { Conference: a way to take part from afar }
  TCalConference = record
    Uri: string;
    { such as AUDIO and VIDEO }
    Features: TStringArray;
    Title: string;
    Language: string;
  end;
  TCalConferenceArray = array of TCalConference;

  TCalError = record
    { the property, '' if the line could not even be split }
    Name: string;
    Message: string;
  end;
  TCalErrorArray = array of TCalError;

  TCalComponent = class;
  TCalComponentClass = class of TCalComponent;
  TCalComponentArray = array of TCalComponent;

  { a property of a component and its values }
  TCalProperty = record
    Name: string;
    Values: TCalValueArray;
  end;

  { Component; also the class of components that have none of their own }
  TCalComponent = class
  private
    FName: string;
    FProps: array of TCalProperty;
    FParts: TCalComponentArray;
    FErrors: TCalErrorArray;
    function IndexOf(const Name: string): Integer;
    procedure AddError(const Name, Message: string);
    function SortedNames(Sorted: Boolean): TStringArray;
    function SameProperties(Other: TCalComponent): Boolean;
    procedure CopyProperties(Source: TCalComponent);
    procedure DateField(const Name: string; const When: TCalWhen);
    procedure PopOthers(const Name: string);
  protected
    { the names of properties that are written first }
    class function CanonicalOrder: TStringArray; virtual;
    { of these properties only one may be there }
    class function Exclusive: TStringArray; virtual;
    { a wrong property is kept as a TCalBroken }
    class function IgnoresErrors: Boolean; virtual;
    procedure Init; virtual;
    { the value of a property that may be there once, of one of the Kinds }
    function SingleWhen(const Name: string; Kinds: TCalWhenKinds;
      const Expected: string): TCalWhen;
    function GetText(Index: Integer): string;
    procedure SetText(Index: Integer; const Value: string);
    function GetTexts(Index: Integer): TStringArray;
    procedure SetTexts(Index: Integer; const Values: TStringArray);
    function GetNumber(Index: Integer): Integer;
    procedure SetNumber(Index: Integer; Value: Integer);
    function GetUtc(Index: Integer): TCalWhen;
    procedure SetUtc(Index: Integer; const When: TCalWhen);
    function GetStampOr(Index: Integer): TCalWhen;
    function GetDates(Index: Integer): TCalWhenArray;
    procedure SetDates(Index: Integer; const Dates: TCalWhenArray);
    function GetDateOnly(Index: Integer): TCalWhen;
    procedure SetDateOnly(Index: Integer; const When: TCalWhen);
    function GetCategories: TStringArray;
    procedure SetCategories(const Names: TStringArray);
    function GetOrganizer: TCalAddress;
    procedure SetOrganizer(Address: TCalAddress);
    function GetDurationField: TCalWhen;
    procedure SetDurationField(const When: TCalWhen);
    function GetConferences: TCalConferenceArray;
    procedure SetConferences(const Items: TCalConferenceArray);
    { the attendees; the component owns them }
    function Attendees: TCalAddressArray;
    function Images: TCalImageArray;
    function RRules: TCalRecurArray;
  public
    { an empty component; its name is that of the class }
    constructor Create; virtual;
    constructor CreateNamed(const Name: string);
    destructor Destroy; override;

    { ---- properties by name ---- }

    function Has(const Name: string): Boolean;
    { how often the property is there }
    function Count(const Name: string): Integer;
    { the names, in the order in which they came }
    function PropertyNames: TStringArray;
    { the first value of a property, or nil }
    function Get(const Name: string): TCalValue;
    function GetAll(const Name: string): TCalValueArray;
    { the first value as a text, or Default }
    function TextOf(const Name: string; const Default: string = ''): string;
    { the date or duration of a property, Nothing if it has none }
    function WhenOf(const Name: string): TCalWhen;
    { DTSTAMP, CREATED and the like, in UTC }
    function UtcField(const Name: string): TCalWhen;
    { These add a value to those that the property has. The type of the value
      follows from the name. The result belongs to the component; its Params
      may be changed. }
    function Add(const Name: string; Value: TCalValue): TCalValue; overload;
    function Add(const Name, Value: string): TCalValue; overload;
    function Add(const Name: string; Value: Integer): TCalValue; overload;
    function Add(const Name: string; const Value: TCalWhen): TCalValue;
      overload;
    { several dates; in one line for RDATE and EXDATE }
    procedure AddDates(const Name: string; const Dates: array of TCalWhen);
    { a file inside the calendar }
    function AddBinary(const Name: string;
      const Bytes: TByteArray): TCalBinary;
    { Value takes the place of all that was there }
    procedure Put(const Name: string; Value: TCalValue);
    procedure Remove(const Name: string);

    { ---- components inside ---- }

    { from now on, this component owns Part }
    procedure AddComponent(Part: TCalComponent);
    { takes Part out and gives it to the program; False if it is not there }
    function Extract(Part: TCalComponent): Boolean;
    { this component and those inside, or only those with the name }
    function Walk(const Name: string = ''): TCalComponentArray;
    function WithUid(const AUid: string): TCalComponentArray;
    function IsEmpty: Boolean;

    { ---- all of it ---- }

    { Sorted puts the properties in an order that does not change; otherwise
      they stay as they were added }
    function ToICal(Sorted: Boolean = True): string;
    procedure SaveToFile(const Filename: string);
    { ==: the order of the components inside does not matter }
    function SameAs(Other: TCalComponent): Boolean;
    { without Recursive, the components inside are left out }
    function Clone(Recursive: Boolean = False): TCalComponent;
    function IsThunderbird: Boolean;
    { All dates on which the component takes place: DTSTART, RRULE and RDATE
      without EXDATE. The program frees the result. For a date without a time
      it has midnight. Events with a RECURRENCE-ID that replace one of the
      dates are not looked at. }
    function Recurrence: TRRuleSet;

    property Name: string read FName;
    property Components: TCalComponentArray read FParts;
    { what was wrong in the lines of this component }
    property Errors: TCalErrorArray read FErrors;

    { ---- common properties ---- }

    property DtStamp: TCalWhen index 0 read GetUtc write SetUtc;
    { DTSTAMP if there is none of its own }
    property Created: TCalWhen index 1 read GetStampOr write SetUtc;
    property LastModified: TCalWhen index 2 read GetStampOr write SetUtc;
    property Uid: string index 0 read GetText write SetText;
    property Comments: TStringArray index 0 read GetTexts write SetTexts;
    { addresses of things that belong to this }
    property Links: TStringArray index 1 read GetTexts write SetTexts;
    { the UIDs of other components }
    property RelatedTo: TStringArray index 2 read GetTexts write SetTexts;
    property Concepts: TStringArray index 3 read GetTexts write SetTexts;
    property RefIds: TStringArray index 4 read GetTexts write SetTexts;
  end;

  { what stays as it is when the start, end or duration changes }
  TCalLock = (clAuto, clStart, clFinish, clDuration);

  { what TCalEvent, TCalTodo and TCalJournal share }
  TCalEntry = class(TCalComponent)
  public
    { with a UID, and DTSTAMP is now }
    constructor CreateNew;
    function AddAttendee(const Email: string;
      const CommonName: string = ''): TCalAddress;
    property DtStart: TCalWhen index 0 read GetDateOnly write SetDateOnly;
    property RecurrenceId: TCalWhen index 3 read GetDateOnly
      write SetDateOnly;
    property Summary: string index 1 read GetText write SetText;
    property Url: string index 4 read GetText write SetText;
    property Color: string index 5 read GetText write SetText;
    { DRAFT, FINAL, CONFIRMED, TENTATIVE, CANCELLED, NEEDS-ACTION, COMPLETED
      or IN-PROCESS; '' if there is none }
    property Status: string index 6 read GetText write SetText;
    { PUBLIC, PRIVATE or CONFIDENTIAL }
    property Classification: string index 7 read GetText write SetText;
    { counts the changes }
    property Sequence: Integer index 0 read GetNumber write SetNumber;
    property Categories: TStringArray read GetCategories write SetCategories;
    property Contacts: TStringArray index 5 read GetTexts write SetTexts;
    property RequestStatus: TStringArray index 6 read GetTexts
      write SetTexts;
    { further dates, which may be periods }
    property RDates: TCalWhenArray index 0 read GetDates write SetDates;
    { dates that are left out }
    property ExDates: TCalWhenArray index 1 read GetDates write SetDates;
    { the component owns what these three give }
    property Organizer: TCalAddress read GetOrganizer write SetOrganizer;
    function Attendees: TCalAddressArray;
    function RRules: TCalRecurArray;
    function Images: TCalImageArray;
  end;

  { what TCalEvent and TCalTodo share }
  TCalTimedEntry = class(TCalEntry)
  private
    procedure Fields(out AStart, AFinish, ADuration: TCalWhen);
    function GetStart: TCalWhen;
    function GetFinish: TCalWhen;
    procedure SetFinishField(const When: TCalWhen);
    procedure ChangeDtStart(const When: TCalWhen);
    function GetDuration: TTimedelta;
    procedure SetDuration(const Value: TTimedelta);
  protected
    class function FinishName: string; virtual; abstract;
    class function Exclusive: TStringArray; override;
  public
    { set_duration, set_start and set_end: Locked is what does not change }
    procedure ChangeDuration(const Value: TTimedelta;
      Locked: TCalLock = clStart);
    procedure ChangeStart(const When: TCalWhen; Locked: TCalLock = clAuto);
    procedure ChangeFinish(const When: TCalWhen; Locked: TCalLock = clStart);
    { raises EInvalidCalendar if the end is before the start; new() does it }
    procedure CheckTimes;
    { the property DURATION, Nothing if it is not there }
    property DurationField: TCalWhen read GetDurationField
      write SetDurationField;
    { these work out what is not there; they raise EIncompleteComponent if
      that is not possible }
    property Start: TCalWhen read GetStart write ChangeDtStart;
    property Finish: TCalWhen read GetFinish write SetFinishField;
    property Duration: TTimedelta read GetDuration write SetDuration;
    property Description: string index 2 read GetText write SetText;
    property Location: string index 3 read GetText write SetText;
    { 1 is the highest, 9 the lowest, 0 none }
    property Priority: Integer index 1 read GetNumber write SetNumber;
    property Conferences: TCalConferenceArray read GetConferences
      write SetConferences;
  end;

  TCalEvent = class(TCalTimedEntry)
  protected
    class function CanonicalOrder: TStringArray; override;
    class function FinishName: string; override;
    class function IgnoresErrors: Boolean; override;
    procedure Init; override;
  public
    property DtEnd: TCalWhen index 1 read GetDateOnly write SetDateOnly;
    { OPAQUE, or TRANSPARENT if the time stays free }
    property Transparency: string index 8 read GetText write SetText;
  end;
  TCalEventArray = array of TCalEvent;

  TCalTodo = class(TCalTimedEntry)
  protected
    class function FinishName: string; override;
    procedure Init; override;
  public
    property Due: TCalWhen index 2 read GetDateOnly write SetDateOnly;
    property Completed: TCalWhen index 3 read GetUtc write SetUtc;
    property PercentComplete: Integer index 2 read GetNumber write SetNumber;
  end;
  TCalTodoArray = array of TCalTodo;

  TCalJournal = class(TCalEntry)
  private
    function GetStart: TCalWhen;
    function GetDescription: string;
    procedure SetDescription(const Value: string);
    procedure SetStart(const When: TCalWhen);
  protected
    procedure Init; override;
  public
    property Start: TCalWhen read GetStart write SetStart;
    property Descriptions: TStringArray index 7 read GetTexts write SetTexts;
    { all of them in one text }
    property Description: string read GetDescription write SetDescription;
  end;
  TCalJournalArray = array of TCalJournal;

  { the times at which somebody is busy }
  TCalFreeBusy = class(TCalComponent)
  private
    function GetPeriods: TCalWhenArray;
  protected
    procedure Init; override;
  public
    constructor CreateNew;
    { DTEND - DTSTART; False if one of them is not there }
    function GetDuration(out Value: TTimedelta): Boolean;
    function Attendees: TCalAddressArray;
    property Start: TCalWhen index 0 read GetDateOnly write SetDateOnly;
    property Finish: TCalWhen index 1 read GetDateOnly write SetDateOnly;
    property Url: string index 4 read GetText write SetText;
    property Organizer: TCalAddress read GetOrganizer write SetOrganizer;
    property Contacts: TStringArray index 5 read GetTexts write SetTexts;
    property RequestStatus: TStringArray index 6 read GetTexts
      write SetTexts;
    { all values of FREEBUSY }
    property Periods: TCalWhenArray read GetPeriods;
  end;
  TCalFreeBusyArray = array of TCalFreeBusy;

  { when an alarm goes off: durations from the start or the end, or times }
  TCalTriggers = record
    FromStart, FromFinish, Absolute: TCalWhenArray;
  end;

  TCalAlarm = class(TCalComponent)
  private
    function GetTrigger: TCalWhen;
    procedure SetTrigger(const When: TCalWhen);
    function GetTriggerRelated: string;
    procedure SetTriggerRelated(const Value: string);
    function GetRepetitions: Integer;
    procedure SetRepetitions(Value: Integer);
    procedure Setup(const AAction: string; const ATrigger: TCalWhen);
  protected
    procedure Init; override;
  public
    { Trigger is a duration, below zero for before the start, or a time }
    constructor CreateDisplay(const ADescription: string;
      const ATrigger: TCalWhen);
    { Attach is the address of a sound }
    constructor CreateAudio(const ATrigger: TCalWhen;
      const Attach: string = '');
    constructor CreateEmail(const ASummary, ADescription: string;
      const ATrigger: TCalWhen; const Emails: array of string);
    { after the alarm, further ones each time Pause has passed }
    procedure Again(const Pause: TTimedelta; Times: Integer);
    function Triggers: TCalTriggers;
    function Attendees: TCalAddressArray;
    { DISPLAY, AUDIO, EMAIL ... }
    property Action: string index 9 read GetText write SetText;
    property Trigger: TCalWhen read GetTrigger write SetTrigger;
    { START or END }
    property TriggerRelated: string read GetTriggerRelated
      write SetTriggerRelated;
    property DurationField: TCalWhen read GetDurationField
      write SetDurationField;
    { REPEAT, at most cMaxAlarmRepeat }
    property Repetitions: Integer read GetRepetitions write SetRepetitions;
    property Acknowledged: TCalWhen index 4 read GetUtc write SetUtc;
    property Summary: string index 1 read GetText write SetText;
    property Description: string index 2 read GetText write SetText;
    { also in X-ALARMUID and X-EVOLUTION-ALARM-UID }
    property Uid: string index 10 read GetText write SetText;
  end;
  TCalAlarmArray = array of TCalAlarm;

  { TimezoneStandard and TimezoneDaylight }
  TCalObservance = class(TCalComponent)
  private
    function GetStart: TCalWhen;
    procedure SetStart(const When: TCalWhen);
    function GetOffset(Index: Integer): TTimedelta;
    procedure SetOffset(Index: Integer; const Value: TTimedelta);
  public
    { always with a time }
    property DtStart: TCalWhen read GetStart write SetStart;
    { these raise EIncompleteComponent if they are not there }
    property OffsetFrom: TTimedelta index 0 read GetOffset write SetOffset;
    property OffsetTo: TTimedelta index 1 read GetOffset write SetOffset;
    property RDates: TCalWhenArray index 0 read GetDates write SetDates;
    property ExDates: TCalWhenArray index 1 read GetDates write SetDates;
    function RRules: TCalRecurArray;
  end;
  TCalStandard = class(TCalObservance)
  protected
    procedure Init; override;
  end;
  TCalDaylight = class(TCalObservance)
  protected
    procedure Init; override;
  end;

  TCalTimezone = class(TCalComponent)
  private
    function MakeZone: TTzInfo;
  protected
    class function CanonicalOrder: TStringArray; override;
    procedure Init; override;
  public
    { from_tzinfo: the rules of Zone, good for the years from FirstDate to
      LastDate. TzId may be left out if the zone has a name. }
    constructor CreateFrom(Zone: TTzInfo; const TzId: string;
      const FirstDate, LastDate: TDateRec); overload;
    constructor CreateFrom(Zone: TTzInfo; const TzId: string = '');
      overload;
    { from_tzid: raises ECalendarError for a name that is not known }
    constructor CreateFrom(const TzId: string); overload;
    { the zone that this describes; with Lookup, one that is known by the name
      goes first. It stays until the program ends. }
    function ToZone(Lookup: Boolean = True): TTzInfo;
    property TzId: string index 11 read GetText write SetText;
  end;
  TCalTimezoneArray = array of TCalTimezone;

  { what TCalAvailability and TCalAvailable share; all times are in UTC }
  TCalHours = class(TCalComponent)
  private
    function GetFinish: TCalWhen;
  public
    constructor CreateNew;
    { from the start to the end; False if there is no end }
    function GetDuration(out Value: TTimedelta): Boolean;
    property Start: TCalWhen index 5 read GetUtc write SetUtc;
    property DtEnd: TCalWhen index 6 read GetUtc write SetUtc;
    property DurationField: TCalWhen read GetDurationField
      write SetDurationField;
    { Nothing if there is no end }
    property Finish: TCalWhen read GetFinish;
    property Summary: string index 1 read GetText write SetText;
    property Description: string index 2 read GetText write SetText;
    property Location: string index 3 read GetText write SetText;
    property Sequence: Integer index 0 read GetNumber write SetNumber;
    property Categories: TStringArray read GetCategories write SetCategories;
    property Contacts: TStringArray index 5 read GetTexts write SetTexts;
  end;

  { AVAILABLE: hours at which somebody can be met }
  TCalAvailable = class(TCalHours)
  protected
    procedure Init; override;
  public
    property RDates: TCalWhenArray index 0 read GetDates write SetDates;
    property ExDates: TCalWhenArray index 1 read GetDates write SetDates;
    function RRules: TCalRecurArray;
  end;
  TCalAvailableArray = array of TCalAvailable;

  { VAVAILABILITY of RFC 7953 }
  TCalAvailability = class(TCalHours)
  protected
    class function CanonicalOrder: TStringArray; override;
    procedure Init; override;
  public
    function Available: TCalAvailableArray;
    { BUSY, BUSY-UNAVAILABLE or BUSY-TENTATIVE }
    property BusyType: string index 12 read GetText write SetText;
    property Classification: string index 7 read GetText write SetText;
    property Url: string index 4 read GetText write SetText;
    property Priority: Integer index 1 read GetNumber write SetNumber;
    property Organizer: TCalAddress read GetOrganizer write SetOrganizer;
  end;
  TCalAvailabilityArray = array of TCalAvailability;

  { Calendar: a calendar file }
  TCalendarFile = class(TCalComponent)
  private
    function GetRefreshInterval: TCalWhen;
    procedure SetRefreshInterval(const When: TCalWhen);
  protected
    class function CanonicalOrder: TStringArray; override;
    procedure Init; override;
  public
    { with a UID, VERSION and PRODID }
    constructor CreateNew(const ACalendarName: string = '';
      const Organization: string = ''; const Language: string = '');
    function Events: TCalEventArray;
    function Todos: TCalTodoArray;
    function Journals: TCalJournalArray;
    function FreeBusy: TCalFreeBusyArray;
    function Availabilities: TCalAvailabilityArray;
    function Timezones: TCalTimezoneArray;
    { the names of the zones that are used, and of those among them that the
      calendar does not describe }
    function UsedTzIds: TStringArray;
    function MissingTzIds: TStringArray;
    { describes them, as other programs may not know the names. A zone that
      is not known here is left out. }
    procedure AddMissingTimezones; overload;
    procedure AddMissingTimezones(const FirstDate, LastDate: TDateRec);
      overload;
    { raises EIncompleteComponent if something is missing that the standard
      wants }
    procedure Validate;
    function Images: TCalImageArray;
    property CalendarName: string index 13 read GetText write SetText;
    property Description: string index 14 read GetText write SetText;
    property Color: string index 15 read GetText write SetText;
    property ProdId: string index 16 read GetText write SetText;
    property Version: string index 17 read GetText write SetText;
    property CalScale: string index 18 read GetText write SetText;
    { REQUEST, REPLY, CANCEL, PUBLISH ... for invitations }
    property Method: string index 19 read GetText write SetText;
    property Url: string index 4 read GetText write SetText;
    { where the calendar can be fetched again }
    property Source: string index 20 read GetText write SetText;
    { how often it should be }
    property RefreshInterval: TCalWhen read GetRefreshInterval
      write SetRefreshInterval;
    property Categories: TStringArray read GetCategories write SetCategories;
  end;
  TCalendarFileArray = array of TCalendarFile;

{ ---- reading ---- }

{ the one calendar in the text of a file; the program frees it }
function ParseCalendar(const S: string): TCalendarFile;
function LoadCalendar(const Filename: string): TCalendarFile;
{ all components at the top; the program frees them }
function ParseAll(const S: string): TCalComponentArray;
{ the one component in S, such as an event }
function Parse(const S: string): TCalComponent;

{ Component.register: components with the name are of the class from now on }
procedure RegisterComponent(const Name: string; AClass: TCalComponentClass);
{ an empty component of the class for the name }
function NewComponent(const Name: string): TCalComponent;

{ ---- dates, times and durations ---- }

function Nothing: TCalWhen;
{ a whole day }
function OnDay(Year, Month, Day: Integer): TCalWhen;
{ Zone is a name such as Europe/Paris or UTC; '' is a time without a zone,
  which means the clock on the wall, wherever one is }
function At(Year, Month, Day, Hour, Minute: Integer;
  const Zone: string = ''): TCalWhen;
function Lasting(Days: Integer; Hours: Integer = 0; Minutes: Integer = 0;
  Seconds: Integer = 0): TCalWhen;
function TimeOfDay(Hour, Minute: Integer; Second: Integer = 0): TCalWhen;
function Period(const Start, Finish: TDateTimeTz): TCalWhen; overload;
function Period(const Start: TDateTimeTz;
  const Duration: TTimedelta): TCalWhen; overload;
operator := (const DT: TDateTimeTz): TCalWhen;
operator := (const Date: TDateRec): TCalWhen;
operator := (const Duration: TTimedelta): TCalWhen;
{ a date is midnight; raises ECalendarError if When has none }
function AsDateTime(const When: TCalWhen): TDateTimeTz;
{ When and a duration later; a date stays a date, so hours do not count }
function Later(const When: TCalWhen; const Duration: TTimedelta): TCalWhen;
function SameWhen(const A, B: TCalWhen): Boolean;
{ str() }
function WhenText(const When: TCalWhen): string;
{ as in a file, such as 20270104T100000 or PT1H }
function WhenToICal(const When: TCalWhen): string;
{ the other way round; TzId is the zone of a time that does not end with Z }
function WhenFromICal(const S: string; const TzId: string = ''): TCalWhen;

{ ---- lines ---- }

{ the escapes of texts }
function EscapeText(const S: string): string;
function UnescapeText(const S: string): string;
{ breaks a long line into several }
function FoldLine(const S: string): string;
{ joins the broken lines of a file; without the empty lines }
function UnfoldLines(const S: string): TStringArray;
{ Contentline.parts, but Value still has its escapes }
procedure SplitLine(const Line: string; out Name: string;
  Params: TCalParameters; out Value: string);

implementation

uses
  Classes, Math, PyStr, StringX, Json, Base64X, Codecs, TimeX, DateUtilX,
  ZoneInfoTz, DateUtilTz, ICalTz, ICalZones;

const
  { TypesFactory: the names that VALUE may have, and the classes in Python }
  TypeNames: array[TCalType] of string = ('BINARY', 'BOOLEAN', 'CAL-ADDRESS',
    'DATE', 'DATE-TIME', 'DURATION', 'FLOAT', 'INTEGER', 'PERIOD', 'RECUR',
    'TEXT', 'TIME', 'URI', 'UTC-OFFSET', 'GEO', 'INLINE', 'DATE-TIME-LIST',
    'CATEGORIES', 'ADR', 'N', 'ORG', 'UNKNOWN', 'UID', 'XML-REFERENCE');
  ClassNames: array[TCalType] of string = ('vBinary', 'vBoolean',
    'vCalAddress', 'vDDDTypes', 'vDDDTypes', 'vDDDTypes', 'vFloat', 'vInt',
    'vPeriod', 'vRecur', 'vText', 'vTime', 'vUri', 'vUTCOffset', 'vGeo',
    'vInline', 'vDDDLists', 'vCategory', 'vAdr', 'vN', 'vOrg', 'vUnknown',
    'vUid', 'vXmlReference');

type
  TNameType = record
    Name: string;
    ValueType: TCalType;
  end;

const
  { types_map; what is not here is of the type ctUnknown }
  NameTypes: array[0..79] of TNameType = (
    (Name: 'CALSCALE'; ValueType: ctText),
    (Name: 'METHOD'; ValueType: ctText),
    (Name: 'PRODID'; ValueType: ctText),
    (Name: 'VERSION'; ValueType: ctText),
    (Name: 'ATTACH'; ValueType: ctUri),
    (Name: 'CATEGORIES'; ValueType: ctCategories),
    (Name: 'CLASS'; ValueType: ctText),
    (Name: 'ADR'; ValueType: ctAdr),
    (Name: 'N'; ValueType: ctN),
    (Name: 'ORG'; ValueType: ctOrg),
    (Name: 'COMMENT'; ValueType: ctText),
    (Name: 'DESCRIPTION'; ValueType: ctText),
    (Name: 'GEO'; ValueType: ctGeo),
    (Name: 'LOCATION'; ValueType: ctText),
    (Name: 'PERCENT-COMPLETE'; ValueType: ctInteger),
    (Name: 'PRIORITY'; ValueType: ctInteger),
    (Name: 'RESOURCES'; ValueType: ctText),
    (Name: 'STATUS'; ValueType: ctText),
    (Name: 'SUMMARY'; ValueType: ctText),
    (Name: 'LINK'; ValueType: ctUri),
    (Name: 'CONCEPT'; ValueType: ctUri),
    (Name: 'REFID'; ValueType: ctText),
    (Name: 'COMPLETED'; ValueType: ctDateTime),
    (Name: 'DTEND'; ValueType: ctDateTime),
    (Name: 'DUE'; ValueType: ctDateTime),
    (Name: 'DTSTART'; ValueType: ctDateTime),
    (Name: 'DURATION'; ValueType: ctDuration),
    (Name: 'FREEBUSY'; ValueType: ctPeriod),
    (Name: 'TRANSP'; ValueType: ctText),
    (Name: 'REFRESH-INTERVAL'; ValueType: ctDuration),
    (Name: 'TZID'; ValueType: ctText),
    (Name: 'TZNAME'; ValueType: ctText),
    (Name: 'TZOFFSETFROM'; ValueType: ctUtcOffset),
    (Name: 'TZOFFSETTO'; ValueType: ctUtcOffset),
    (Name: 'TZURL'; ValueType: ctUri),
    (Name: 'ATTENDEE'; ValueType: ctCalAddress),
    (Name: 'CONTACT'; ValueType: ctText),
    (Name: 'ORGANIZER'; ValueType: ctCalAddress),
    (Name: 'RECURRENCE-ID'; ValueType: ctDateTime),
    (Name: 'RELATED-TO'; ValueType: ctText),
    (Name: 'URL'; ValueType: ctUri),
    (Name: 'CONFERENCE'; ValueType: ctUri),
    (Name: 'SOURCE'; ValueType: ctUri),
    (Name: 'UID'; ValueType: ctText),
    (Name: 'EXDATE'; ValueType: ctDateTimeList),
    (Name: 'EXRULE'; ValueType: ctRecur),
    (Name: 'RDATE'; ValueType: ctDateTimeList),
    (Name: 'RRULE'; ValueType: ctRecur),
    (Name: 'ACTION'; ValueType: ctText),
    (Name: 'REPEAT'; ValueType: ctInteger),
    (Name: 'TRIGGER'; ValueType: ctDuration),
    (Name: 'ACKNOWLEDGED'; ValueType: ctDateTime),
    (Name: 'PROXIMITY'; ValueType: ctText),
    (Name: 'CREATED'; ValueType: ctDateTime),
    (Name: 'DTSTAMP'; ValueType: ctDateTime),
    (Name: 'LAST-MODIFIED'; ValueType: ctDateTime),
    (Name: 'SEQUENCE'; ValueType: ctInteger),
    (Name: 'REQUEST-STATUS'; ValueType: ctText),
    { the names of parameters are in the same map }
    (Name: 'ALTREP'; ValueType: ctUri),
    (Name: 'CN'; ValueType: ctText),
    (Name: 'CUTYPE'; ValueType: ctText),
    (Name: 'DELEGATED-FROM'; ValueType: ctCalAddress),
    (Name: 'DELEGATED-TO'; ValueType: ctCalAddress),
    (Name: 'DIR'; ValueType: ctUri),
    (Name: 'ENCODING'; ValueType: ctText),
    (Name: 'FBTYPE'; ValueType: ctText),
    (Name: 'FMTTYPE'; ValueType: ctText),
    (Name: 'PARTSTAT'; ValueType: ctText),
    (Name: 'RANGE'; ValueType: ctText),
    (Name: 'RELATED'; ValueType: ctText),
    (Name: 'RELTYPE'; ValueType: ctText),
    (Name: 'ROLE'; ValueType: ctText),
    (Name: 'VALUE'; ValueType: ctText),
    (Name: 'LANGUAGE'; ValueType: ctText),
    (Name: 'MEMBER'; ValueType: ctCalAddress),
    (Name: 'RSVP'; ValueType: ctBoolean),
    (Name: 'SENT-BY'; ValueType: ctCalAddress),
    (Name: 'LABEL'; ValueType: ctText),
    (Name: 'LINKREL'; ValueType: ctText),
    (Name: 'GAP'; ValueType: ctDuration));

procedure Invalid(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EInvalidCalendar.Create(Msg);
end;

procedure Incomplete(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EIncompleteComponent.Create(Msg);
end;

{ names are ASCII nearly always }
function UpperName(const S: string): string;
begin
  if PyStr.IsAscii(S) then
    Result := UpperCase(S)
  else
    Result := PyStr.Upper(S);
end;

{ for_property }
function TypeFor(const Name, ValueParam: string): TCalType;
var
  I: Integer;
begin
  if (Name = 'RDATE') or (Name = 'EXDATE') then
    Exit(ctDateTimeList);
  if ValueParam <> '' then
    for Result in TCalType do
      if TypeNames[Result] = UpperCase(ValueParam) then
        Exit;
  for I := 0 to High(NameTypes) do
    if NameTypes[I].Name = Name then
      Exit(NameTypes[I].ValueType);
  Result := ctUnknown;
end;

function DeltaIsZero(const D: TTimedelta): Boolean;
begin
  Result := (D.Days = 0) and (D.Seconds = 0) and (D.Microseconds = 0);
end;

function Seconds(S: Int64): TTimedelta;
begin
  Result := DateTimeX.TimedeltaMake(0, S, 0);
end;

{ ---- parser/string.py, parser/property.py ---- }

function EscapeText(const S: string): string;
var
  I: Integer;
  B: TStringBuilder;
begin
  { \N counts as a new line here already }
  Result := StringReplace(S, '\N', #10, [rfReplaceAll]);
  B := PyTypes.SBCreate;
  I := 1;
  while I <= Length(Result) do
  begin
    case Result[I] of
      '\': PyTypes.SBAppend(B, '\\');
      ';': PyTypes.SBAppend(B, '\;');
      ',': PyTypes.SBAppend(B, '\,');
      #10: PyTypes.SBAppend(B, '\n');
      #13:
      begin
        PyTypes.SBAppend(B, '\n');
        if (I < Length(Result)) and (Result[I + 1] = #10) then
          Inc(I);
      end;
      else PyTypes.SBAppend(B, Result[I]);
    end;
    Inc(I);
  end;
  Result := PyTypes.SBToString(B);
end;

{ unescape_backslash }
function UnescapeText(const S: string): string;
var
  I, N: Integer;
begin
  if Pos('\', S) = 0 then
    Exit(S);
  Result := '';
  SetLength(Result, Length(S));
  I := 1;
  N := 0;
  while I <= Length(S) do
  begin
    Inc(N);
    Result[N] := S[I];
    if (S[I] = '\') and (I < Length(S)) then
      case S[I + 1] of
        '\', ',', ';', ':':
        begin
          Inc(I);
          Result[N] := S[I];
        end;
        'n', 'N':
        begin
          Inc(I);
          Result[N] := #10;
        end;
      end;
    Inc(I);
  end;
  SetLength(Result, N);
end;

{ split_on_unescaped_comma and split_on_unescaped_semicolon }
function SplitUnescaped(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '\') and (I < Length(S)) then
      Inc(I)
    else if S[I] = Sep then
    begin
      Insert(UnescapeText(Copy(S, Start, I - Start)), Result,
        Length(Result));
      Start := I + 1;
    end;
    Inc(I);
  end;
  Insert(UnescapeText(Copy(S, Start, Length(S))), Result, Length(Result));
end;

function FoldLine(const S: string): string;
const
  cLimit = 75;
  cBreak = #13#10' ';
var
  I, Size, Used, From: Integer;
  B: TStringBuilder;
begin
  if Length(S) < cLimit then
    Exit(S);
  B := PyTypes.SBCreate;
  I := 1;
  Used := 0;
  From := 1;
  while I <= Length(S) do
  begin
    { the bytes of one character }
    Size := 1;
    while (I + Size <= Length(S)) and (Ord(S[I + Size]) and $C0 = $80) do
      Inc(Size);
    if (Used > 0) and (Used + Size >= cLimit) then
    begin
      { avoid splitting escaped values across a folded line boundary }
      if (Used > 1) and (S[I - 1] in ['\', '^']) then
      begin
        PyTypes.SBAppend(B, Copy(S, From, I - 1 - From));
        From := I - 1;
      end
      else
      begin
        PyTypes.SBAppend(B, Copy(S, From, I - From));
        From := I;
      end;
      PyTypes.SBAppend(B, cBreak);
      Used := I - From;
    end;
    Inc(Used, Size);
    Inc(I, Size);
  end;
  PyTypes.SBAppend(B, Copy(S, From, Length(S)));
  Result := PyTypes.SBToString(B);
end;

function UnfoldLines(const S: string): TStringArray;
var
  I, N, P: Integer;
  Line: string;

  { past one line break, if there is one at P }
  function Skip(var P: Integer): Boolean;
  begin
    Result := True;
    if (P <= Length(S)) and (S[P] = #10) then
      Inc(P)
    else if (P < Length(S)) and (S[P] = #13) and (S[P + 1] = #10) then
      Inc(P, 2)
    else
      Result := False;
  end;

  procedure Take(Finish: Integer);
  begin
    Line := Line + Copy(S, I, Finish - I);
  end;

  procedure Flush;
  begin
    if Line = '' then
      Exit;
    if N = Length(Result) then
      SetLength(UnfoldLines, N * 2 + 16);
    UnfoldLines[N] := Line;
    Inc(N);
    Line := '';
  end;

begin
  Result := nil;
  N := 0;
  Line := '';
  { I is where the text begins that has not been taken yet }
  I := 1;
  P := 1;
  while P <= Length(S) do
  begin
    if not (S[P] in [#10, #13]) then
    begin
      Inc(P);
      Continue;
    end;
    Take(P);
    I := P;
    if not Skip(P) then
    begin
      { a carriage return on its own }
      Inc(P);
      Continue;
    end;
    { a fold may have empty lines in it }
    while Skip(P) do ;
    if (P <= Length(S)) and (S[P] in [' ', #9]) then
      Inc(P)
    else
      Flush;
    I := P;
  end;
  Take(Length(S) + 1);
  Flush;
  SetLength(Result, N);
end;

{ validate_token }
procedure CheckToken(const Name: string);
var
  I: Integer;
  Ch: string;
begin
  I := 1;
  while (I <= Length(Name)) and
    (Name[I] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '.', '-']) do
    Inc(I);
  if (Name <> '') and (I > Length(Name)) then
    Exit;
  if (Name = '') or PyStr.IsAscii(Name) then
    Invalid(Name);
  for Ch in PyStr.Chars(Name) do
    if not PyStr.IsAlnum(Ch) and not (Ch[1] in ['_', '.', '-']) then
      Invalid(Name);
end;

{ ---- parser/parameter.py ---- }

function QSplit(const S: string; Sep: Char;
  MaxSplit: Integer = -1): TStringArray;
var
  I, Start: Integer;
  Quoted: Boolean;
begin
  Result := nil;
  Start := 1;
  Quoted := False;
  for I := 1 to Length(S) do
  begin
    if S[I] = '"' then
      Quoted := not Quoted;
    if not Quoted and (S[I] = Sep) then
    begin
      Insert(Copy(S, Start, I - Start), Result, Length(Result));
      Start := I + 1;
    end;
    if (I = Length(S)) or (Length(Result) = MaxSplit) then
    begin
      Insert(Copy(S, Start, Length(S)), Result, Length(Result));
      Break;
    end;
  end;
end;

function DQuote(const S: string; Always: Boolean): string;
begin
  Result := StringReplace(S, '"', '''', [rfReplaceAll]);
  if Always or (Pos(',', Result) > 0) or (Pos(';', Result) > 0) or
    (Pos(':', Result) > 0) or (Pos(#$E2#$80#$99, Result) > 0) then
    Result := '"' + Result + '"';
end;

function Rfc6868Escape(const S: string): string;
begin
  Result := StringReplace(S, '^', '^^', [rfReplaceAll]);
  Result := StringReplace(Result, #13#10, '^n', [rfReplaceAll]);
  Result := StringReplace(Result, #13, '^n', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '^n', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '^''', [rfReplaceAll]);
end;

function Rfc6868Unescape(const S: string): string;
var
  I: Integer;
begin
  if Pos('^', S) = 0 then
    Exit(S);
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '^') and (I < Length(S)) and
      (S[I + 1] in ['^', 'n', '''']) then
    begin
      Inc(I);
      case S[I] of
        '^': Result := Result + '^';
        'n': Result := Result + LineEnding;
        else Result := Result + '"';
      end;
    end
    else
      Result := Result + S[I];
    Inc(I);
  end;
end;

{ validate_param_value }
procedure CheckParam(const S: string; Quoted: Boolean);
var
  Ch: Char;
begin
  for Ch in S do
    if (Ch in [#0..#8, #10..#31, #127, '"']) or
      (not Quoted and (Ch in [',', ':', ';'])) then
      Invalid(S);
end;

function TCalParameters.IndexOf(const Name: string): Integer;
var
  Key: string;
begin
  Key := UpperName(Name);
  for Result := 0 to High(FNames) do
    if FNames[Result] = Key then
      Exit;
  Result := -1;
end;

function TCalParameters.Has(const Name: string): Boolean;
begin
  Result := IndexOf(Name) >= 0;
end;

function TCalParameters.Count: Integer;
begin
  Result := Length(FNames);
end;

function TCalParameters.Names: TStringArray;
begin
  Result := Copy(FNames);
end;

function TCalParameters.GetValue(const Name: string): string;
begin
  Result := PyStr.Join(',', GetList(Name));
end;

procedure TCalParameters.SetValue(const Name, Value: string);
begin
  SetList(Name, [Value]);
end;

function TCalParameters.GetList(const Name: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  I := IndexOf(Name);
  if I >= 0 then
    Result := Copy(FValues[I]);
end;

procedure TCalParameters.SetList(const Name: string;
  const Items: array of string);
var
  I, J: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
  begin
    I := Length(FNames);
    SetLength(FNames, I + 1);
    SetLength(FValues, I + 1);
    FNames[I] := UpperName(Name);
  end;
  FValues[I] := nil;
  SetLength(FValues[I], Length(Items));
  for J := 0 to High(Items) do
    FValues[I][J] := Items[J];
end;

procedure TCalParameters.Remove(const Name: string);
var
  I: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
    Exit;
  Delete(FNames, I, 1);
  Delete(FValues, I, 1);
end;

procedure TCalParameters.Clear;
begin
  FNames := nil;
  FValues := nil;
end;

procedure TCalParameters.Assign(Source: TCalParameters);
var
  I: Integer;
begin
  FNames := Copy(Source.FNames);
  FValues := nil;
  SetLength(FValues, Length(Source.FValues));
  for I := 0 to High(FValues) do
    FValues[I] := Copy(Source.FValues[I]);
end;

function TCalParameters.SameValue(const Name: string;
  Other: TCalParameters): Boolean;
var
  I: Integer;
  A, B: TStringArray;
begin
  if Has(Name) <> Other.Has(Name) then
    Exit(False);
  A := GetList(Name);
  B := Other.GetList(Name);
  if Length(A) <> Length(B) then
    Exit(False);
  for I := 0 to High(A) do
    if A[I] <> B[I] then
      Exit(False);
  Result := True;
end;

{ the places of Names in the order of their bytes, which is also that of
  their code points }
function SortTexts(const Names: TStringArray): TStringArray;
var
  I, J: Integer;
  S: string;
begin
  Result := Copy(Names);
  for I := 1 to High(Result) do
  begin
    S := Result[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Result[J], S) > 0) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := S;
  end;
end;

function TCalParameters.ToICal(Sorted: Boolean): string;
var
  Order, Items: TStringArray;
  Name, Item, Joined: string;
  Always: Boolean;
begin
  Result := '';
  Order := FNames;
  if Sorted then
    Order := SortTexts(FNames);
  for Name in Order do
  begin
    Items := GetList(Name);
    if (Name = 'TZID') and (Length(Items) = 1) and (Items[0] = 'UTC') then
      Continue;
    case Name of
      'ALTREP', 'DELEGATED-FROM', 'DELEGATED-TO', 'DIR', 'MEMBER',
      'SENT-BY', 'X-ADDRESS', 'X-TITLE', 'LINKREL': Always := True;
      'CN': Always := (Length(Items) = 1) and ((Pos(' ', Items[0]) > 0) or
        (Pos('''', Items[0]) > 0));
      else Always := False;
    end;
    Joined := '';
    for Item in Items do
      Joined := Joined + ',' + DQuote(Rfc6868Escape(Item), Always);
    Delete(Joined, 1, 1);
    if Result <> '' then
      Result := Result + ';';
    Result := Result + Name + '=' + Joined;
  end;
end;

procedure TCalParameters.FromICal(const S: string);
var
  Param, Item: string;
  Parts, Items: TStringArray;
begin
  Clear;
  for Param in QSplit(S, ';') do
    try
      Parts := QSplit(Param, '=', 1);
      if Length(Parts) <> 2 then
        Invalid(Format('not enough values to unpack (expected 2, got %d)',
          [Length(Parts)]));
      CheckToken(Parts[0]);
      Items := nil;
      for Item in QSplit(Parts[1], ',') do
        if (Item <> '') and (Item[1] = '"') and
          (Item[Length(Item)] = '"') then
        begin
          CheckParam(PyStr.Strip(Item, '"'), True);
          Insert(Rfc6868Unescape(PyStr.Strip(Item, '"')), Items,
            Length(Items));
        end
        else
        begin
          CheckParam(Item, False);
          Insert(Rfc6868Unescape(Item), Items, Length(Items));
        end;
      if Items = nil then
        SetValue(Parts[0], '')
      else
        SetList(Parts[0], Items);
    except
      on E: ECalendarError do
        Invalid(StringX.PythonReprStr(Param) +
          ' is not a valid parameter string: ' + E.Message);
    end;
end;

{ ---- parser/content_line.py ---- }

{ _strip_ows_around_delimiters: blanks beside ; and = outside of quotes }
function StripBlanks(const S: string): string;
var
  I: Integer;
  Quoted, AfterDelimiter: Boolean;
  Blanks: string;

  procedure Put(const Ch: string);
  begin
    if not AfterDelimiter then
      StripBlanks := StripBlanks + Blanks;
    Blanks := '';
    StripBlanks := StripBlanks + Ch;
    AfterDelimiter := False;
  end;

begin
  if (Pos(' ', S) = 0) and (Pos(#9, S) = 0) then
    Exit(S);
  Result := '';
  Blanks := '';
  Quoted := False;
  AfterDelimiter := False;
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '\') and not Quoted then
    begin
      Put(Copy(S, I, 2));
      Inc(I);
    end
    else if S[I] = '"' then
    begin
      Quoted := not Quoted;
      Put('"');
    end
    else if not Quoted and (S[I] in [' ', #9]) then
      Blanks := Blanks + S[I]
    else if not Quoted and (S[I] in [';', '=']) then
    begin
      Blanks := '';
      { also a blank behind a backslash }
      while (Result <> '') and (Result[Length(Result)] in [' ', #9]) do
        SetLength(Result, Length(Result) - 1);
      Put(S[I]);
      AfterDelimiter := True;
    end
    else
      Put(S[I]);
    Inc(I);
  end;
  Result := PyStr.Strip(Result);
end;

{ _escape_string and _unescape_string }
function HideEscapes(const S: string): string;
begin
  Result := StringReplace(S, '%', '%25', [rfReplaceAll]);
  Result := StringReplace(Result, '\,', '%2C', [rfReplaceAll]);
  Result := StringReplace(Result, '\:', '%3A', [rfReplaceAll]);
  Result := StringReplace(Result, '\;', '%3B', [rfReplaceAll]);
  Result := StringReplace(Result, '\\', '%5C', [rfReplaceAll]);
end;

function ShowEscapes(const S: string): string;
begin
  if Pos('%', S) = 0 then
    Exit(S);
  Result := StringReplace(S, '%2C', ',', [rfReplaceAll]);
  Result := StringReplace(Result, '%3A', ':', [rfReplaceAll]);
  Result := StringReplace(Result, '%3B', ';', [rfReplaceAll]);
  Result := StringReplace(Result, '%5C', '\', [rfReplaceAll]);
  Result := StringReplace(Result, '%25', '%', [rfReplaceAll]);
end;

procedure SplitLine(const Line: string; out Name: string;
  Params: TCalParameters; out Value: string);
var
  I, J, NameEnd, ValueStart: Integer;
  Quoted, Escaped: Boolean;
begin
  Name := '';
  Value := '';
  NameEnd := 0;
  ValueStart := 0;
  Quoted := False;
  Escaped := False;
  for I := 1 to Length(Line) do
  begin
    if (Line[I] = '"') and not Escaped then
      Quoted := not Quoted
    else if (Line[I] = '\') and not Quoted then
    begin
      Escaped := True;
      Continue;
    end
    else if not Quoted and not Escaped then
    begin
      if (Line[I] in [':', ';']) and (NameEnd = 0) then
        NameEnd := I;
      if Line[I] = ':' then
      begin
        ValueStart := I;
        Break;
      end;
    end;
    Escaped := False;
  end;
  try
    { No colon found - value is empty, use end of string }
    if ValueStart <= 1 then
      ValueStart := Length(Line) + 1;
    if NameEnd <= 1 then
      Name := Line
    else
      Name := Copy(Line, 1, NameEnd - 1);
    Name := PyStr.Strip(Name);
    if (Pos(' ', Name) > 0) or (Pos(#9, Name) > 0) then
      Name := StringReplace(StringReplace(Name, ' ', '', [rfReplaceAll]),
        #9, '', [rfReplaceAll]);
    CheckToken(Name);
    { No delimiter or empty parameter section }
    if (NameEnd <= 1) or (NameEnd + 1 = ValueStart) then
      Invalid('Invalid content line');
    Params.Clear;
    if ValueStart > NameEnd then
      Params.FromICal(HideEscapes(StripBlanks(Copy(Line, NameEnd + 1,
        ValueStart - NameEnd - 1))));
    for I := 0 to High(Params.FNames) do
      for J := 0 to High(Params.FValues[I]) do
        Params.FValues[I][J] := ShowEscapes(Params.FValues[I][J]);
    Value := Copy(Line, ValueStart + 1, Length(Line));
  except
    on E: ECalendarError do
      Invalid('Content line could not be parsed into parts: ''' + Line +
        ''': ' + E.Message);
  end;
end;

{ ---- numbers as Python reads them ---- }

{ int(S): Digits is the number without blanks, underscores and leading
  zeros }
function ReadInt(const Text: string; out Digits: string): Boolean;
var
  S: string;
  I: Integer;
  Minus: Boolean;
begin
  Digits := '';
  S := PyStr.Strip(Text);
  Minus := Copy(S, 1, 1) = '-';
  if (S <> '') and (S[1] in ['+', '-']) then
    Delete(S, 1, 1);
  Result := (S <> '') and (S[1] <> '_') and (S[Length(S)] <> '_') and
    (Pos('__', S) = 0);
  if not Result then
    Exit;
  for I := 1 to Length(S) do
    if S[I] in ['0'..'9'] then
    begin
      if (Digits <> '') or (S[I] <> '0') then
        Digits := Digits + S[I];
    end
    else if S[I] <> '_' then
      Exit(False);
  if Digits = '' then
    Digits := '0'
  else if Minus then
    Digits := '-' + Digits;
end;

{ int() of a few characters of a date; raises for anything else }
function PartInt(const S: string; At, Len: Integer): Integer;
var
  Digits: string;
begin
  if not ReadInt(Copy(S, At, Len), Digits) then
    Invalid('');
  Result := StrToInt(Digits);
end;

{ vInt.from_ical }
function ReadInteger(const S: string): Integer;
var
  Digits: string;
  V: Int64;
begin
  if not ReadInt(S, Digits) then
    Invalid('Expected int, got: ' + S);
  if (Length(Digits) > 12) or not TryStrToInt64(Digits, V) or
    (V < Low(Integer)) or (V > High(Integer)) then
    Invalid('Integer ' + Digits + ' is outside the RFC 5545 range ' +
      '[-2147483648, 2147483647]');
  Result := V;
end;

{ float(S), for finite numbers }
function ReadFloat(const Text: string; out V: Double): Boolean;
var
  S, Whole, Fraction, Exponent, Digits: string;
  P: Integer;
  Minus: Boolean;

  function Clean(var Part: string): Boolean;
  var
    I: Integer;
  begin
    Result := (Part = '') or ((Part[1] <> '_') and
      (Part[Length(Part)] <> '_') and (Pos('__', Part) = 0));
    Part := StringReplace(Part, '_', '', [rfReplaceAll]);
    for I := 1 to Length(Part) do
      if not (Part[I] in ['0'..'9']) then
        Exit(False);
  end;

begin
  V := 0;
  Result := False;
  S := LowerCase(PyStr.Strip(Text));
  Minus := Copy(S, 1, 1) = '-';
  if (S <> '') and (S[1] in ['+', '-']) then
    Delete(S, 1, 1);
  Exponent := '0';
  P := Pos('e', S);
  if P > 0 then
  begin
    if not ReadInt(Copy(S, P + 1, Length(S)), Exponent) or
      (Copy(S, P + 1, Length(S)) <> PyStr.Strip(Copy(S, P + 1,
      Length(S)))) then
      Exit;
    SetLength(S, P - 1);
  end;
  Fraction := '';
  P := Pos('.', S);
  if P > 0 then
  begin
    Fraction := Copy(S, P + 1, Length(S));
    SetLength(S, P - 1);
  end;
  Whole := S;
  if not Clean(Whole) or not Clean(Fraction) or
    ((Whole = '') and (Fraction = '')) then
    Exit;
  if not ReadInt('0' + Whole, Digits) then
    Exit;
  if Length(Exponent) > 6 then
  begin
    if Exponent[1] <> '-' then
      Exit;
    Exponent := '-99999';
  end;
  { Json rounds as Python does }
  V := Json.PythonFloatParse(Digits + '.' + Fraction + '0e' +
    Exponent);
  if Minus then
    V := -V;
  Result := Abs(V) <= Math.MaxDouble;
end;

{ ---- dates and durations ---- }

function Nothing: TCalWhen;
begin
  Result.Kind := cwNone;
  Result.DT := DateTimeTz.Make(1, 1, 1);
  Result.Finish := Result.DT;
  Result.Duration := Seconds(0);
  Result.ByDuration := False;
end;

operator := (const DT: TDateTimeTz): TCalWhen;
begin
  Result := Nothing;
  Result.Kind := cwDateTime;
  Result.DT := DT;
end;

operator := (const Date: TDateRec): TCalWhen;
begin
  Result := Nothing;
  Result.Kind := cwDate;
  Result.DT.Date := Date;
end;

operator := (const Duration: TTimedelta): TCalWhen;
begin
  Result := Nothing;
  Result.Kind := cwDuration;
  Result.Duration := Duration;
end;

function OnDay(Year, Month, Day: Integer): TCalWhen;
begin
  Result := DateTimeX.DateCreate(Year, Month, Day);
end;

function At(Year, Month, Day, Hour, Minute: Integer;
  const Zone: string): TCalWhen;
var
  DT: TDateTimeTz;
begin
  DT := DateTimeTz.Make(Year, Month, Day, Hour, Minute);
  if Zone <> '' then
  begin
    DT.Tz := ICalZones.LocateZone(Zone);
    if DT.Tz = nil then
      Invalid('Unknown timezone ' + Zone + '.');
  end;
  Result := DT;
end;

function Lasting(Days: Integer; Hours: Integer; Minutes: Integer;
  Seconds: Integer): TCalWhen;
begin
  Result := DateTimeX.TimedeltaMake(Days, Int64(Hours) * 3600 +
    Int64(Minutes) * 60 + Seconds);
end;

function TimeOfDay(Hour, Minute: Integer; Second: Integer): TCalWhen;
begin
  Result := DateTimeTz.Make(1, 1, 1, Hour, Minute, Second);
  Result.Kind := cwTime;
end;

function Period(const Start, Finish: TDateTimeTz): TCalWhen;
begin
  Result := Start;
  Result.Kind := cwPeriod;
  Result.Finish := Finish;
  Result.Duration := DateTimeTz.Diff(Finish, Start);
end;

function Period(const Start: TDateTimeTz;
  const Duration: TTimedelta): TCalWhen;
begin
  Result := Start;
  Result.Kind := cwPeriod;
  Result.Finish := DateTimeTz.Add(Start, Duration);
  Result.Duration := Duration;
  Result.ByDuration := True;
end;

function AsDateTime(const When: TCalWhen): TDateTimeTz;
begin
  if not (When.Kind in [cwDate, cwDateTime, cwPeriod]) then
    Invalid('a date or datetime is needed here, not ' + WhenText(When));
  Result := When.DT;
end;

function Later(const When: TCalWhen; const Duration: TTimedelta): TCalWhen;
begin
  if When.Kind = cwDate then
    Result := DateTimeX.DateAddDays(When.DT.Date, Duration.Days)
  else
    Result := DateTimeTz.Add(AsDateTime(When), Duration);
end;

{ below 0 for A < B; both are dates or both have a time }
function CompareWhen(const A, B: TCalWhen): Integer;
begin
  if (A.Kind = cwDate) <> (B.Kind = cwDate) then
    Invalid('a date and a datetime cannot be compared');
  Result := DateTimeTz.Compare(AsDateTime(A), AsDateTime(B));
end;

function SameWhen(const A, B: TCalWhen): Boolean;
begin
  if A.Kind <> B.Kind then
    Exit(False);
  case A.Kind of
    cwNone: Result := True;
    cwDate, cwDateTime, cwTime: Result := DateTimeTz.Equal(A.DT, B.DT);
    cwDuration:
      Result := DateTimeX.TimedeltaCompare(A.Duration, B.Duration) = 0;
    else
    begin
      Result := (A.ByDuration = B.ByDuration) and
        DateTimeTz.Equal(A.DT, B.DT);
      if Result and A.ByDuration then
        Result := DateTimeX.TimedeltaCompare(A.Duration, B.Duration) = 0
      else if Result then
        Result := DateTimeTz.Equal(A.Finish, B.Finish);
    end;
  end;
end;

function WhenText(const When: TCalWhen): string;
begin
  case When.Kind of
    cwNone: Result := '';
    cwDate: Result := DateTimeX.DateIsoFormat(When.DT.Date);
    cwDateTime: Result := DateTimeTz.Text(When.DT);
    cwTime: Result := DateTimeTz.IsoFormat(DateTimeTz.TimeOf(When.DT));
    cwDuration: Result := DateTimeX.TimedeltaToString(When.Duration);
    else
    begin
      Result := DateTimeTz.Text(When.DT) + ' - ';
      if When.ByDuration then
        Result := Result + DateTimeX.TimedeltaToString(When.Duration)
      else
        Result := Result + DateTimeTz.Text(When.Finish);
    end;
  end;
end;

{ vDuration.to_ical }
function DurationToICal(const Duration: TTimedelta): string;
var
  D: TTimedelta;
  Hours, Minutes, Secs: Integer;
begin
  Result := 'P';
  D := Duration;
  if D.Days < 0 then
  begin
    Result := '-P';
    D := DateTimeX.TimedeltaNeg(D);
  end;
  if (D.Days <> 0) or (D.Seconds = 0) then
    Result := Result + IntToStr(D.Days) + 'D';
  if D.Seconds = 0 then
    Exit;
  Result := Result + 'T';
  Hours := D.Seconds div 3600;
  Minutes := D.Seconds mod 3600 div 60;
  Secs := D.Seconds mod 60;
  if Hours <> 0 then
    Result := Result + IntToStr(Hours) + 'H';
  if (Minutes <> 0) or ((Hours <> 0) and (Secs <> 0)) then
    Result := Result + IntToStr(Minutes) + 'M';
  if Secs <> 0 then
    Result := Result + IntToStr(Secs) + 'S';
end;

{ vDatetime.to_ical }
function MomentToICal(const DT: TDateTimeTz; Utc: Boolean): string;
begin
  Result := Format('%.4d%.2d%.2dT%.2d%.2d%.2d', [DT.Date.Year, DT.Date.Month,
    DT.Date.Day, DT.Time.Hour, DT.Time.Minute, DT.Time.Second]);
  if Utc or ICalZones.IsUtc(DT) then
    Result := Result + 'Z';
end;

function ShowWhen(const When: TCalWhen; Utc: Boolean): string;
begin
  case When.Kind of
    cwNone: Result := '';
    cwDate: Result := Format('%.4d%.2d%.2d', [When.DT.Date.Year,
      When.DT.Date.Month, When.DT.Date.Day]);
    cwDateTime: Result := MomentToICal(When.DT, Utc);
    cwTime: Result := Copy(MomentToICal(When.DT, Utc), 10, 7);
    cwDuration: Result := DurationToICal(When.Duration);
    else
    begin
      { vPeriod }
      if DateTimeTz.Compare(When.DT, When.Finish) > 0 then
        Invalid('Start time is greater than end time');
      Result := MomentToICal(When.DT, False) + '/';
      if When.ByDuration then
        Result := Result + DurationToICal(When.Duration)
      else
        Result := Result + MomentToICal(When.Finish, False);
    end;
  end;
end;

function WhenToICal(const When: TCalWhen): string;
begin
  Result := ShowWhen(When, False);
end;

{ vDuration.from_ical }
function ReadDuration(const S: string): TTimedelta;
const
  Units: array[0..4] of Char = ('W', 'D', 'H', 'M', 'S');
  Sizes: array[0..4] of Int64 = (604800, 86400, 3600, 60, 1);
var
  I, Start, U: Integer;
  Minus: Boolean;
  Total, N: Int64;

  procedure Wrong;
  begin
    Invalid('Invalid iCalendar duration: ' + S);
  end;

  procedure TooLong;
  begin
    Invalid('Impractical iCalendar duration: ' + S);
  end;

begin
  I := 1;
  Minus := Copy(S, 1, 1) = '-';
  if (S <> '') and (S[1] in ['+', '-']) then
    Inc(I);
  if Copy(S, I, 1) <> 'P' then
    Wrong;
  Inc(I);
  Total := 0;
  { the unit that may come next }
  U := 0;
  while I <= Length(S) do
  begin
    if S[I] = 'T' then
    begin
      if U > 2 then
        Wrong;
      { also marks that the T was there }
      U := 2;
      Inc(I);
      if (I > Length(S)) or (Pos('T', Copy(S, I, Length(S))) > 0) then
      begin
        if I <= Length(S) then
          Wrong;
        Break;
      end;
    end;
    Start := I;
    while (I <= Length(S)) and (S[I] in ['0'..'9']) do
      Inc(I);
    if (I = Start) or (I > Length(S)) then
      Wrong;
    while (U <= 4) and (Units[U] <> S[I]) do
      Inc(U);
    if (U > 4) or ((U >= 2) <> (Pos('T', Copy(S, 1, I)) > 0)) then
      Wrong;
    if I - Start > 15 then
      TooLong;
    N := StrToInt64(Copy(S, Start, I - Start));
    if N > 86400000000000 div Sizes[U] then
      TooLong;
    Total := Total + N * Sizes[U];
    Inc(U);
    Inc(I);
  end;
  if Total >= Int64(86400) * 1000000000 then
    TooLong;
  Result := Seconds(Total);
  if Minus then
    Result := DateTimeX.TimedeltaNeg(Result);
end;

{ vDatetime.from_ical }
function ReadMoment(const S: string; Zone: TTzInfo): TDateTimeTz;
var
  Before, Middle, Value: string;
begin
  PyStr.RPartition(S, ':', Before, Middle, Value);
  Result := DateTimeTz.Make(1, 1, 1);
  if (Length(Value) < 15) or (Value[9] <> 'T') then
    Invalid('Wrong datetime format: ' + S);
  try
    Result := DateTimeTz.Make(PartInt(Value, 1, 4), PartInt(Value, 5, 2),
      PartInt(Value, 7, 2), PartInt(Value, 10, 2), PartInt(Value, 12, 2),
      PartInt(Value, 14, 2), 0, Zone);
  except
    on E: EArgumentException do
      Invalid('Wrong datetime format: ' + S);
  end;
  if (Zone <> nil) or (Length(Value) = 15) then
    Exit;
  if Copy(Value, 16, Length(Value)) <> 'Z' then
    Invalid('Wrong datetime format: ' + S);
  Result.Tz := DateTimeTz.Utc;
end;

{ vDate.from_ical }
function ReadDate(const S: string): TDateRec;
var
  I: Integer;
begin
  Result := DateTimeX.DateMin;
  for I := 1 to Length(S) do
    if not (S[I] in ['0'..'9']) then
      Invalid('Wrong date format ' + S);
  try
    Result := DateTimeX.DateCreate(StrToInt(Copy(S, 1, 4)),
      StrToInt(Copy(S, 5, 2)), StrToInt(Copy(S, 7, 2)));
  except
    on E: EArgumentException do
      Invalid('Wrong date format ' + S);
  end;
end;

{ vTime.from_ical }
function ReadTime(const S: string; Zone: TTzInfo): TDateTimeTz;
var
  Before, Middle, Value: string;
  Utc: Boolean;
  I: Integer;
begin
  PyStr.RPartition(S, ':', Before, Middle, Value);
  Utc := (Value <> '') and (Value[Length(Value)] = 'Z');
  if Utc then
    SetLength(Value, Length(Value) - 1);
  Result := DateTimeTz.Make(1, 1, 1);
  if Length(Value) <> 6 then
    Invalid('Expected time, got: ' + Value);
  for I := 1 to 6 do
    if not (Value[I] in ['0'..'9']) then
      Invalid('Expected time, got: ' + Value);
  if Zone = nil then
    if Utc then
      Zone := DateTimeTz.Utc;
  try
    Result := DateTimeTz.Make(1, 1, 1, StrToInt(Copy(Value, 1, 2)),
      StrToInt(Copy(Value, 3, 2)), StrToInt(Copy(Value, 5, 2)), 0, Zone);
  except
    on E: EArgumentException do
      Invalid('Expected time, got: ' + Value);
  end;
end;

{ vPeriod.from_ical }
function ReadPeriod(const S, TzId: string): TCalWhen;
var
  Parts: TStringArray;
  First, Second: TCalWhen;
begin
  First := Nothing;
  Second := Nothing;
  Parts := PyStr.Split(S, '/');
  try
    if Length(Parts) <> 2 then
      Invalid('');
    First := WhenFromICal(Parts[0], TzId);
    Second := WhenFromICal(Parts[1], TzId);
    if not (First.Kind in [cwDate, cwDateTime]) or
      not (Second.Kind in [cwDate, cwDateTime, cwDuration]) then
      Invalid('');
  except
    on E: EArgumentException do
      Invalid('Expected period format, got: ' + S);
  end;
  { a date is midnight in the zone of the other one }
  if (First.Kind = cwDate) and (Second.Kind = cwDateTime) then
    First.DT.Tz := Second.DT.Tz;
  if Second.Kind = cwDate then
    Second.DT.Tz := First.DT.Tz;
  if Second.Kind = cwDuration then
    Result := Period(First.DT, Second.Duration)
  else
    Result := Period(First.DT, Second.DT);
end;

{ vDDDTypes.from_ical }
function WhenFromICal(const S: string; const TzId: string): TCalWhen;
var
  U: string;
  Zone: TTzInfo;
begin
  U := UpperCase(Copy(S, 1, 2));
  if (Copy(U, 1, 1) = 'P') or (U = '-P') or (U = '+P') then
    Exit(ReadDuration(S));
  if Pos('/', S) > 0 then
    Exit(ReadPeriod(S, TzId));
  Zone := nil;
  if (TzId <> '') and (Length(S) <= 32) then
    Zone := ICalZones.LocateZone(TzId);
  Result := Nothing;
  case PyStr.Len(S) of
    15, 16: Result := ReadMoment(S, Zone);
    8:
    begin
      Result := ReadDate(S);
      if Zone <> nil then
      begin
        Result.Kind := cwDateTime;
        Result.DT.Tz := Zone;
      end;
    end;
    6, 7:
    begin
      Result := ReadTime(S, Zone);
      Result.Kind := cwTime;
    end;
    else Invalid('Expected datetime, date, or time. Got: ''' + S + '''');
  end;
end;

{ vUTCOffset.to_ical }
function OffsetToICal(const Offset: TTimedelta): string;
var
  D: TTimedelta;
  Secs: Int64;
begin
  Result := '+';
  D := Offset;
  if D.Days < 0 then
  begin
    Result := '-';
    D := DateTimeX.TimedeltaNeg(D);
  end;
  Secs := D.Seconds;
  Result := Result + Format('%.2d%.2d', [D.Days * 24 + Secs div 3600,
    Secs mod 3600 div 60]);
  if Secs mod 60 <> 0 then
    Result := Result + Format('%.2d', [Secs mod 60]);
end;

{ vUTCOffset.from_ical }
function ReadOffset(const S: string): TTimedelta;
var
  Total: Int64;
begin
  Total := 0;
  try
    Total := Int64(PartInt(S, 2, 2)) * 3600 + PartInt(S, 4, 2) * 60;
    if Length(S) > 5 then
      Inc(Total, PartInt(S, 6, 2));
  except
    on E: ECalendarError do
      Invalid('Expected UTC offset, got: ' + S);
  end;
  if Total >= 86400 then
    Invalid('Offset must be less than 24 hours, was ' + S);
  if Copy(S, 1, 1) = '-' then
    Total := -Total;
  Result := Seconds(Total);
end;

{ ---- values ---- }

constructor TCalValue.Create(AType: TCalType);
begin
  inherited Create;
  FType := AType;
  FParams := TCalParameters.Create;
end;

destructor TCalValue.Destroy;
begin
  FParams.Free;
  inherited Destroy;
end;

function TCalValue.Text: string;
begin
  Result := ToICal;
end;

function TCalValue.SameAs(Other: TCalValue): Boolean;
begin
  Result := (Other.ClassType = ClassType) and (Other.FType = FType) and
    (Other.ToICal = ToICal);
end;

function TCalValue.Clone: TCalValue;
begin
  Result := Duplicate;
  Result.FType := FType;
  Result.FParams.Assign(FParams);
end;

constructor TCalText.Create(const AValue: string; AType: TCalType);
begin
  inherited Create(AType);
  FValue := AValue;
  if (AType in [ctUri, ctXmlReference, ctCalAddress, ctInline]) and
    ((Pos(#13, AValue) > 0) or (Pos(#10, AValue) > 0)) then
    case AType of
      ctCalAddress: Invalid('A CAL-ADDRESS value may not contain CR or LF ' +
        'characters: ' + StringX.PythonReprStr(AValue));
      ctInline: Invalid('An inline value may not contain CR or LF ' +
        'characters: ' + StringX.PythonReprStr(AValue));
      else Invalid('A URI value may not contain CR or LF characters: ' +
        StringX.PythonReprStr(AValue));
    end;
end;

function TCalText.Duplicate: TCalValue;
begin
  Result := TCalText.Create(FValue, ValueType);
end;

function TCalText.ToICal: string;
begin
  if ValueType in [ctText, ctUid] then
    Result := EscapeText(FValue)
  else
    Result := FValue;
end;

function TCalText.Text: string;
begin
  Result := FValue;
end;

function TCalText.SameAs(Other: TCalValue): Boolean;
begin
  Result := (Other is TCalText) and (TCalText(Other).FValue = FValue);
end;

constructor TCalBroken.Create(const AValue, AExpectedType, APropertyName,
  AParseError: string);
begin
  inherited Create(AValue, ctText);
  FExpectedType := AExpectedType;
  FPropertyName := APropertyName;
  FParseError := AParseError;
end;

function TCalBroken.Duplicate: TCalValue;
begin
  Result := TCalBroken.Create(FValue, FExpectedType, FPropertyName,
    FParseError);
end;

const
  AddressParams: array[0..8] of string = ('CN', 'CUTYPE', 'ROLE', 'PARTSTAT',
    'SENT-BY', 'DIR', 'LANGUAGE', 'DELEGATED-FROM', 'DELEGATED-TO');
  AddressDefaults: array[0..8] of string = ('', 'INDIVIDUAL',
    'REQ-PARTICIPANT', 'NEEDS-ACTION', '', '', '', '', '');

function WithMailTo(const Email: string): string;
begin
  Result := Email;
  if LowerCase(Copy(Email, 1, 7)) <> 'mailto:' then
    Result := 'mailto:' + Email;
end;

constructor TCalAddress.Create(const Uri: string);
begin
  inherited Create(Uri, ctCalAddress);
end;

constructor TCalAddress.CreateEmail(const Email: string;
  const ACommonName: string);
begin
  Create(WithMailTo(Email));
  if ACommonName <> '' then
    CommonName := ACommonName;
end;

function TCalAddress.Duplicate: TCalValue;
begin
  Result := TCalAddress.Create(FValue);
end;

function TCalAddress.Email: string;
begin
  Result := FValue;
  if LowerCase(Copy(Result, 1, 7)) = 'mailto:' then
    Delete(Result, 1, 7);
end;

function TCalAddress.GetParam(Index: Integer): string;
begin
  if not Params.Has(AddressParams[Index]) then
    Exit(AddressDefaults[Index]);
  Result := Params[AddressParams[Index]];
  { CUTYPE, ROLE and PARTSTAT }
  if Index in [1..3] then
    Result := UpperCase(Result);
end;

procedure TCalAddress.SetParam(Index: Integer; const AValue: string);
begin
  if AValue = '' then
    Params.Remove(AddressParams[Index])
  { SENT-BY and the DELEGATED ones }
  else if Index in [4, 7, 8] then
    Params[AddressParams[Index]] := WithMailTo(AValue)
  else
    Params[AddressParams[Index]] := AValue;
end;

function TCalAddress.GetRsvp: Boolean;
begin
  Result := UpperCase(Params['RSVP']) = 'TRUE';
end;

procedure TCalAddress.SetRsvp(AValue: Boolean);
begin
  if AValue then
    Params['RSVP'] := 'TRUE'
  else
    Params['RSVP'] := 'FALSE';
end;

constructor TCalInteger.Create(AValue: Integer; AType: TCalType);
begin
  inherited Create(AType);
  FValue := AValue;
end;

function TCalInteger.Duplicate: TCalValue;
begin
  Result := TCalInteger.Create(FValue, ValueType);
end;

function TCalInteger.ToICal: string;
begin
  if ValueType <> ctBoolean then
    Result := IntToStr(FValue)
  else if FValue <> 0 then
    Result := 'TRUE'
  else
    Result := 'FALSE';
end;

function TCalInteger.SameAs(Other: TCalValue): Boolean;
begin
  Result := ((Other is TCalInteger) and
    (TCalInteger(Other).FValue = FValue)) or
    ((Other is TCalFloat) and (TCalFloat(Other).FValue = FValue));
end;

constructor TCalFloat.Create(AValue: Double);
begin
  inherited Create(ctFloat);
  FValue := AValue;
end;

function TCalFloat.Duplicate: TCalValue;
begin
  Result := TCalFloat.Create(FValue);
end;

function TCalFloat.ToICal: string;
begin
  Result := Json.PythonFloatRepr(FValue);
end;

function TCalFloat.SameAs(Other: TCalValue): Boolean;
begin
  Result := ((Other is TCalFloat) and (TCalFloat(Other).FValue = FValue)) or
    ((Other is TCalInteger) and (TCalInteger(Other).FValue = FValue));
end;

constructor TCalBinary.Create(const ABytes: TByteArray);
begin
  inherited Create(ctBinary);
  FBytes := Copy(ABytes);
  Params['ENCODING'] := 'BASE64';
  Params['VALUE'] := 'BINARY';
end;

function TCalBinary.Duplicate: TCalValue;
begin
  Result := TCalBinary.Create(FBytes);
end;

function TCalBinary.ToICal: string;
begin
  Result := Base64X.B64Encode(FBytes);
end;

{ vBinary.from_ical }
function ReadBinary(const S: string): TByteArray;
begin
  Result := nil;
  try
    Result := Base64X.B64DecodeStrict(S);
  except
    on E: Exception do
      Invalid('Not valid base 64 encoding.');
  end;
end;

constructor TCalGeo.Create(ALatitude, ALongitude: Double);
begin
  inherited Create(ctGeo);
  FLatitude := ALatitude;
  FLongitude := ALongitude;
end;

function TCalGeo.Duplicate: TCalValue;
begin
  Result := TCalGeo.Create(FLatitude, FLongitude);
end;

function TCalGeo.ToICal: string;
begin
  Result := Json.PythonFloatRepr(FLatitude) + ';' +
    Json.PythonFloatRepr(FLongitude);
end;

constructor TCalFields.Create(const AFields: array of string;
  AType: TCalType);
var
  I: Integer;
begin
  inherited Create(AType);
  case AType of
    ctAdr: if Length(AFields) <> 7 then
      Invalid(Format('ADR must have exactly 7 fields, got %d',
        [Length(AFields)]));
    ctN: if Length(AFields) <> 5 then
      Invalid(Format('N must have exactly 5 fields, got %d',
        [Length(AFields)]));
    ctOrg: if Length(AFields) < 1 then
      Invalid('ORG must have at least 1 field (organization name)');
  end;
  SetLength(FFields, Length(AFields));
  for I := 0 to High(AFields) do
    FFields[I] := AFields[I];
end;

function TCalFields.Duplicate: TCalValue;
begin
  Result := TCalFields.Create(FFields, ValueType);
end;

function TCalFields.ToICal: string;
var
  I: Integer;
  Sep: Char;
begin
  Sep := ';';
  if ValueType = ctCategories then
    Sep := ',';
  Result := '';
  for I := 0 to High(FFields) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + EscapeText(FFields[I]);
  end;
end;

{ update_tzid_from }
procedure ZoneToParams(const DT: TDateTimeTz; Params: TCalParameters);
var
  TzId: string;
begin
  if not ICalZones.MomentTzId(DT, TzId) then
    Params.Remove('TZID')
  else if TzId <> 'UTC' then
    Params['TZID'] := TzId;
end;

constructor TCalDateValue.Create(const AWhen: TCalWhen; AType: TCalType);
begin
  inherited Create(AType);
  if AWhen.Kind = cwNone then
    Invalid('You must use datetime, date, timedelta, time or tuple (for ' +
      'periods)');
  if (AType = ctTime) and (AWhen.Kind <> cwTime) then
    Invalid('Expected a datetime.time, got: ' + WhenText(AWhen));
  if AType = ctPeriod then
  begin
    if AWhen.Kind <> cwPeriod then
      Invalid('a period is needed here, not ' + WhenText(AWhen));
    if DateTimeTz.Compare(AWhen.DT, AWhen.Finish) > 0 then
      Invalid('Start time is greater than end time');
  end;
  FWhen := AWhen;
  case AWhen.Kind of
    cwDate: Params['VALUE'] := 'DATE';
    cwTime: if AType <> ctTime then
      Params['VALUE'] := 'TIME';
    cwDateTime: if AType = ctDuration then
      Params['VALUE'] := 'DATE-TIME';
    cwPeriod: Params['VALUE'] := 'PERIOD';
  end;
  if (AWhen.Kind in [cwDateTime, cwTime]) or (AType = ctPeriod) then
    ZoneToParams(AWhen.DT, Params);
end;

function TCalDateValue.Duplicate: TCalValue;
begin
  Result := TCalDateValue.Create(FWhen, ValueType);
end;

function TCalDateValue.ToICal: string;
begin
  Result := ShowWhen(FWhen, Params['TZID'] = 'UTC');
end;

function TCalDateValue.Text: string;
begin
  Result := WhenText(FWhen);
end;

function TCalDateValue.SameAs(Other: TCalValue): Boolean;
var
  I: Integer;
  Theirs: TCalParameters;

  function Matters(const Name: string): Boolean;
  begin
    Result := (Name <> 'TZID') and (Name <> 'VALUE') and
      (Copy(Name, 1, 2) <> 'X-');
  end;

begin
  if Other is TCalDateList then
    Exit(Other.SameAs(Self));
  if not (Other is TCalDateValue) then
    Exit(False);
  Theirs := Other.Params;
  for I := 0 to High(Params.FNames) do
    if Matters(Params.FNames[I]) and
      not Params.SameValue(Params.FNames[I], Theirs) then
      Exit(False);
  for I := 0 to High(Theirs.FNames) do
    if Matters(Theirs.FNames[I]) and
      not Params.Has(Theirs.FNames[I]) then
      Exit(False);
  Result := SameWhen(FWhen, TCalDateValue(Other).FWhen);
end;

constructor TCalDateList.Create(const ADates: array of TCalWhen);
var
  I: Integer;
  TzId: string;
begin
  inherited Create(ctDateTimeList);
  SetLength(FDates, Length(ADates));
  for I := 0 to High(ADates) do
  begin
    if ADates[I].Kind = cwNone then
      Invalid('You must use datetime, date, timedelta, time or tuple (for ' +
        'periods)');
    FDates[I] := ADates[I];
    if ADates[I].Kind = cwPeriod then
      Params['VALUE'] := 'PERIOD';
    if (ADates[I].Kind in [cwDateTime, cwTime, cwPeriod]) and
      ICalZones.MomentTzId(ADates[I].DT, TzId) and (TzId <> 'UTC') then
      Params['TZID'] := TzId;
  end;
end;

function TCalDateList.Duplicate: TCalValue;
begin
  Result := TCalDateList.Create(FDates);
end;

function TCalDateList.ToICal: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FDates) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + WhenToICal(FDates[I]);
  end;
end;

function TCalDateList.SameAs(Other: TCalValue): Boolean;
var
  I: Integer;
  Theirs: TCalWhenArray;
begin
  if Other is TCalDateList then
    Theirs := TCalDateList(Other).FDates
  else if Other is TCalDateValue then
    Theirs := TCalWhenArray.Create(TCalDateValue(Other).FWhen)
  else
    Exit(False);
  if Length(Theirs) <> Length(FDates) then
    Exit(False);
  for I := 0 to High(FDates) do
    if not SameWhen(FDates[I], Theirs[I]) then
      Exit(False);
  Result := True;
end;

constructor TCalOffset.Create(const AOffset: TTimedelta);
begin
  inherited Create(ctUtcOffset);
  FOffset := AOffset;
end;

function TCalOffset.Duplicate: TCalValue;
begin
  Result := TCalOffset.Create(FOffset);
end;

function TCalOffset.ToICal: string;
begin
  Result := OffsetToICal(FOffset);
end;

{ ---- vRecur ---- }

const
  RecurOrder: array[0..16] of string = ('RSCALE', 'FREQ', 'UNTIL', 'COUNT',
    'INTERVAL', 'BYSECOND', 'BYMINUTE', 'BYHOUR', 'BYDAY', 'BYWEEKDAY',
    'BYMONTHDAY', 'BYYEARDAY', 'BYWEEKNO', 'BYMONTH', 'BYSETPOS', 'WKST',
    'SKIP');

{ vWeekday.from_ical }
function ReadWeekday(const S: string): string;
var
  Day: string;
  I: Integer;
begin
  Result := UpperCase(S);
  Day := Result;
  if (Day <> '') and (Day[1] in ['+', '-']) then
    Delete(Day, 1, 1);
  I := 0;
  while (I < 2) and (Day <> '') and (Day[1] in ['0'..'9']) do
  begin
    Delete(Day, 1, 1);
    Inc(I);
  end;
  case Day of
    'SU', 'MO', 'TU', 'WE', 'TH', 'FR', 'SA': ;
    else Invalid('Expected weekday abbreviation, got: ' + S);
  end;
end;

{ vMonth: a number, with L behind it for a leap month }
function ReadMonth(const S: string): string;
var
  Digits, Mark: string;
  I: Integer;
begin
  Digits := S;
  Mark := '';
  if (S <> '') and (S[Length(S)] = 'L') then
  begin
    Mark := 'L';
    SetLength(Digits, Length(S) - 1);
  end;
  for I := 1 to Length(Digits) do
    if not (Digits[I] in ['0'..'9']) then
    begin
      Digits := '';
      Break;
    end;
  if Digits = '' then
    Invalid('Invalid month: ' + StringX.PythonReprStr(S));
  if not ReadInt(Digits, Result) then
    Result := '0';
  Result := Result + Mark;
end;

{ vFrequency.from_ical }
function ReadFrequency(const S: string): string;
begin
  Result := UpperCase(S);
  case Result of
    'SECONDLY', 'MINUTELY', 'HOURLY', 'DAILY', 'WEEKLY', 'MONTHLY',
    'YEARLY': ;
    else Invalid('Expected frequency, got: ' + S);
  end;
end;

{ one of the values of a part of a rule, as it will be written }
function ReadRecurItem(const Name, S: string): string;
begin
  case Name of
    'COUNT', 'INTERVAL', 'BYSECOND', 'BYMINUTE', 'BYHOUR', 'BYWEEKNO',
    'BYMONTHDAY', 'BYYEARDAY', 'BYSETPOS':
      Result := IntToStr(ReadInteger(S));
    'BYMONTH': Result := ReadMonth(S);
    'UNTIL': Result := WhenToICal(WhenFromICal(S));
    'WKST', 'BYDAY', 'BYWEEKDAY': Result := ReadWeekday(S);
    'FREQ': Result := ReadFrequency(S);
    'SKIP':
    begin
      Result := S;
      if (S <> 'OMIT') and (S <> 'FORWARD') and (S <> 'BACKWARD') then
        Invalid(StringX.PythonReprStr(S) + ' is not a valid vSkip');
    end;
    else Result := EscapeText(S);
  end;
end;

constructor TCalRecur.Create(const Rule: string);
var
  Part: string;
  Pair: TStringArray;
begin
  inherited Create(ctRecur);
  for Part in PyStr.Split(Rule, ';') do
  begin
    { E.g. incorrect trailing semicolon, like (issue #157) }
    Pair := PyStr.Split(Part, '=');
    if Length(Pair) = 2 then
      Store(Pair[0], Pair[1]);
  end;
end;

function TCalRecur.Duplicate: TCalValue;
begin
  Result := TCalRecur.Create;
  TCalRecur(Result).FNames := Copy(FNames);
  TCalRecur(Result).FItems := Copy(FItems);
end;

function TCalRecur.GetPart(const Name: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FNames) do
    if FNames[I] = UpperName(Name) then
      Result := FItems[I];
end;

function TCalRecur.Has(const Name: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(FNames) do
    if FNames[I] = UpperName(Name) then
      Result := True;
end;

procedure TCalRecur.Store(const Name, Value: string);
var
  Key, Item, Joined: string;
  I: Integer;
begin
  Key := UpperName(Name);
  Joined := '';
  for Item in PyStr.Split(Value, ',') do
    Joined := Joined + ',' + ReadRecurItem(Key, Item);
  Delete(Joined, 1, 1);
  for I := 0 to High(FNames) do
    if FNames[I] = Key then
    begin
      FItems[I] := Joined;
      Exit;
    end;
  Insert(Key, FNames, Length(FNames));
  Insert(Joined, FItems, Length(FItems));
end;

procedure TCalRecur.SetPart(const Name, Value: string);
var
  I: Integer;
begin
  if Value <> '' then
  begin
    Store(Name, Value);
    Exit;
  end;
  for I := High(FNames) downto 0 do
    if FNames[I] = UpperName(Name) then
    begin
      Delete(FNames, I, 1);
      Delete(FItems, I, 1);
    end;
end;

function TCalRecur.GetUntil: TCalWhen;
begin
  Result := Nothing;
  if Has('UNTIL') then
    Result := WhenFromICal(PyStr.Split(GetPart('UNTIL'), ',')[0]);
end;

procedure TCalRecur.SetUntil(const When: TCalWhen);
begin
  SetPart('UNTIL', WhenToICal(When));
end;

function TCalRecur.ToICal: string;
var
  Name: string;
  Known: string;

  procedure Put(const Name: string);
  begin
    if ToICal <> '' then
      ToICal := ToICal + ';';
    ToICal := ToICal + Name + '=' + GetPart(Name);
  end;

begin
  Result := '';
  Known := ';';
  for Name in RecurOrder do
  begin
    Known := Known + Name + ';';
    if Has(Name) then
      Put(Name);
  end;
  for Name in SortTexts(FNames) do
    if Pos(';' + Name + ';', Known) = 0 then
      Put(Name);
end;

function TCalRecur.SameAs(Other: TCalValue): Boolean;
begin
  Result := (Other is TCalRecur) and (Other.ToICal = ToICal);
end;

{ ---- from the text of a line to a value ---- }

{ from_ical of the class that the type has in Python, and its constructor }
function ReadValue(AType: TCalType; const S, TzId: string): TCalValue;
var
  Items: TStringArray;
  Dates: TCalWhenArray;
  When: TCalWhen;
  I: Integer;
  Latitude, Longitude: Double;
  Count: Integer;
begin
  Result := nil;
  if (TzId <> '') and not (AType in [ctDate, ctDateTime, ctDuration, ctTime,
    ctPeriod, ctDateTimeList]) then
  begin
    { the TypeError that Python has here }
    Count := 2;
    if AType in [ctBinary, ctGeo, ctCategories, ctAdr, ctN, ctOrg] then
      Count := 1;
    Items := PyStr.Split('s ');
    if Count = 1 then
      Items[0] := '';
    case AType of
      ctUid: AType := ctText;
      ctXmlReference: AType := ctUri;
    end;
    Invalid(Format('%s.from_ical() takes %d positional argument%s but %d ' +
      'were given', [ClassNames[AType], Count, Items[0], Count + 1]));
  end;
  case AType of
    ctText, ctUid, ctInline, ctUnknown: Result := TCalText.Create(S, AType);
    ctUri, ctXmlReference:
      try
        Result := TCalText.Create(S, AType);
      except
        on E: ECalendarError do
          Invalid('Expected , got: ' + S);
      end;
    ctCalAddress: Result := TCalAddress.Create(S);
    ctInteger: Result := TCalInteger.Create(ReadInteger(S));
    ctBoolean:
      case UpperCase(S) of
        'TRUE': Result := TCalInteger.Create(1, ctBoolean);
        'FALSE': Result := TCalInteger.Create(0, ctBoolean);
        else Invalid('Expected ''TRUE'' or ''FALSE''. Got ' + S);
      end;
    ctFloat:
    begin
      if not ReadFloat(S, Latitude) then
        Invalid('Expected float value, got: ' + S);
      Result := TCalFloat.Create(Latitude);
    end;
    ctGeo:
    begin
      Items := PyStr.Split(S, ';');
      Latitude := 0;
      Longitude := 0;
      if (Length(Items) <> 2) or not ReadFloat(Items[0], Latitude) or
        not ReadFloat(Items[1], Longitude) then
        Invalid('Expected ''float;float'' , got: ' + S);
      Result := TCalGeo.Create(Latitude, Longitude);
    end;
    ctBinary: Result := TCalBinary.Create(ReadBinary(S));
    ctUtcOffset: Result := TCalOffset.Create(ReadOffset(S));
    ctRecur: Result := TCalRecur.Create(S);
    ctCategories:
      Result := TCalFields.Create(SplitUnescaped(S, ','), ctCategories);
    ctAdr, ctN, ctOrg:
    begin
      Items := SplitUnescaped(S, ';');
      if (AType = ctAdr) and (Length(Items) <> 7) then
        Invalid(Format('ADR must have exactly 7 fields, got %d: %s',
          [Length(Items), S]));
      if (AType = ctN) and (Length(Items) <> 5) then
        Invalid(Format('N must have exactly 5 fields, got %d: %s',
          [Length(Items), S]));
      Result := TCalFields.Create(Items, AType);
    end;
    ctDateTimeList:
    begin
      Items := PyStr.Split(S, ',');
      SetLength(Dates, Length(Items));
      for I := 0 to High(Items) do
        Dates[I] := WhenFromICal(Items[I], TzId);
      Result := TCalDateList.Create(Dates);
    end;
    ctPeriod: Result := TCalDateValue.Create(ReadPeriod(S, TzId), ctPeriod);
    ctTime:
    begin
      When := ReadTime(S, ICalZones.LocateZone(TzId));
      When.Kind := cwTime;
      Result := TCalDateValue.Create(When, ctTime);
    end;
    else Result := TCalDateValue.Create(WhenFromICal(S, TzId), AType);
  end;
end;

{ ---- which class a component has ---- }

type
  TRegistered = record
    Name: string;
    AClass: TCalComponentClass;
  end;

var
  Registered: array of TRegistered;

function ClassFor(const Name: string): TCalComponentClass;
var
  I: Integer;
begin
  for I := 0 to High(Registered) do
    if Registered[I].Name = Name then
      Exit(Registered[I].AClass);
  case Name of
    'VCALENDAR': Result := TCalendarFile;
    'VEVENT': Result := TCalEvent;
    'VTODO': Result := TCalTodo;
    'VJOURNAL': Result := TCalJournal;
    'VFREEBUSY': Result := TCalFreeBusy;
    'VTIMEZONE': Result := TCalTimezone;
    'STANDARD': Result := TCalStandard;
    'DAYLIGHT': Result := TCalDaylight;
    'VALARM': Result := TCalAlarm;
    'AVAILABLE': Result := TCalAvailable;
    'VAVAILABILITY': Result := TCalAvailability;
    else Result := TCalComponent;
  end;
end;

procedure RegisterComponent(const Name: string; AClass: TCalComponentClass);
var
  Key: string;
  Found: TCalComponentClass;
begin
  Key := UpperName(Name);
  Found := ClassFor(Key);
  if Found = AClass then
    Exit;
  if Found <> TCalComponent then
    Invalid('Component ''' + Key + ''' is already registered as ' +
      Found.ClassName);
  SetLength(Registered, Length(Registered) + 1);
  Registered[High(Registered)].Name := Key;
  Registered[High(Registered)].AClass := AClass;
end;

function NewComponent(const Name: string): TCalComponent;
var
  Key: string;
begin
  Key := UpperName(Name);
  Result := ClassFor(Key).Create;
  Result.FName := Key;
end;

{ ---- TCalComponent: tables of the common properties ---- }

type
  TTextField = record
    Name: string;
    { read if Name is not there }
    Other: string;
    { Other is written too }
    Both: Boolean;
    { among several values, the one without a LANGUAGE counts }
    Languages: Boolean;
    Default: string;
  end;

const
  TextFields: array[0..20] of TTextField = (
    (Name: 'UID'; Other: ''; Both: False; Languages: False; Default: ''),
    (Name: 'SUMMARY'; Other: ''; Both: False; Languages: True; Default: ''),
    (Name: 'DESCRIPTION'; Other: ''; Both: False; Languages: True;
      Default: ''),
    (Name: 'LOCATION'; Other: ''; Both: False; Languages: True;
      Default: ''),
    (Name: 'URL'; Other: ''; Both: False; Languages: False; Default: ''),
    (Name: 'COLOR'; Other: ''; Both: False; Languages: False; Default: ''),
    (Name: 'STATUS'; Other: ''; Both: False; Languages: False; Default: ''),
    (Name: 'CLASS'; Other: ''; Both: False; Languages: False;
      Default: 'PUBLIC'),
    (Name: 'TRANSP'; Other: ''; Both: False; Languages: False;
      Default: 'OPAQUE'),
    (Name: 'ACTION'; Other: ''; Both: False; Languages: False; Default: ''),
    (Name: 'UID'; Other: 'X-ALARMUID;X-EVOLUTION-ALARM-UID'; Both: False;
      Languages: False; Default: ''),
    (Name: 'TZID'; Other: ''; Both: False; Languages: False; Default: ''),
    (Name: 'BUSYTYPE'; Other: ''; Both: False; Languages: False;
      Default: 'BUSY-UNAVAILABLE'),
    (Name: 'NAME'; Other: 'X-WR-CALNAME'; Both: True; Languages: True;
      Default: ''),
    (Name: 'DESCRIPTION'; Other: 'X-WR-CALDESC'; Both: True;
      Languages: True; Default: ''),
    (Name: 'COLOR'; Other: 'X-APPLE-CALENDAR-COLOR'; Both: False;
      Languages: False; Default: ''),
    (Name: 'PRODID'; Other: ''; Both: False; Languages: False; Default: ''),
    (Name: 'VERSION'; Other: ''; Both: False; Languages: False;
      Default: ''),
    (Name: 'CALSCALE'; Other: ''; Both: False; Languages: False;
      Default: 'GREGORIAN'),
    (Name: 'METHOD'; Other: ''; Both: False; Languages: False; Default: ''),
    (Name: 'SOURCE'; Other: ''; Both: False; Languages: False;
      Default: ''));

  ListFields: array[0..7] of string = ('COMMENT', 'LINK', 'RELATED-TO',
    'CONCEPT', 'REFID', 'CONTACT', 'REQUEST-STATUS', 'DESCRIPTION');
  NumberFields: array[0..2] of string = ('SEQUENCE', 'PRIORITY',
    'PERCENT-COMPLETE');
  UtcFields: array[0..6] of string = ('DTSTAMP', 'CREATED', 'LAST-MODIFIED',
    'COMPLETED', 'ACKNOWLEDGED', 'DTSTART', 'DTEND');
  DateListFields: array[0..1] of string = ('RDATE', 'EXDATE');
  DateFields: array[0..3] of string = ('DTSTART', 'DTEND', 'DUE',
    'RECURRENCE-ID');

{ ---- TCalComponent: properties by name ---- }

constructor TCalComponent.Create;
begin
  inherited Create;
  Init;
end;

constructor TCalComponent.CreateNamed(const Name: string);
begin
  Create;
  FName := UpperName(Name);
end;

destructor TCalComponent.Destroy;
var
  All: TCalComponentArray;
  I, J: Integer;
begin
  for I := 0 to High(FProps) do
    for J := 0 to High(FProps[I].Values) do
      FProps[I].Values[J].Free;
  if FParts <> nil then
  begin
    { not one inside the other: a file may nest them very deeply }
    All := Walk;
    for I := 0 to High(All) do
      All[I].FParts := nil;
    for I := 1 to High(All) do
      All[I].Free;
  end;
  inherited Destroy;
end;

procedure TCalComponent.Init;
begin
end;

class function TCalComponent.CanonicalOrder: TStringArray;
begin
  Result := nil;
end;

class function TCalComponent.Exclusive: TStringArray;
begin
  Result := nil;
end;

class function TCalComponent.IgnoresErrors: Boolean;
begin
  Result := False;
end;

function TCalComponent.IndexOf(const Name: string): Integer;
var
  Key: string;
begin
  Key := UpperName(Name);
  for Result := 0 to High(FProps) do
    if FProps[Result].Name = Key then
      Exit;
  Result := -1;
end;

procedure TCalComponent.AddError(const Name, Message: string);
begin
  SetLength(FErrors, Length(FErrors) + 1);
  FErrors[High(FErrors)].Name := Name;
  FErrors[High(FErrors)].Message := Message;
end;

function TCalComponent.Has(const Name: string): Boolean;
begin
  Result := IndexOf(Name) >= 0;
end;

function TCalComponent.Count(const Name: string): Integer;
begin
  Result := Length(GetAll(Name));
end;

function TCalComponent.PropertyNames: TStringArray;
begin
  Result := SortedNames(False);
end;

function TCalComponent.SortedNames(Sorted: Boolean): TStringArray;
var
  Order, Rest: TStringArray;
  I, N: Integer;
  AName: string;
begin
  Result := nil;
  SetLength(Result, Length(FProps));
  for I := 0 to High(FProps) do
    Result[I] := FProps[I].Name;
  if not Sorted then
    Exit;
  Order := CanonicalOrder;
  Rest := SortTexts(Result);
  N := 0;
  for AName in Order do
    if Has(AName) then
    begin
      Result[N] := AName;
      Inc(N);
    end;
  for AName in Rest do
  begin
    I := High(Order);
    while (I >= 0) and (Order[I] <> AName) do
      Dec(I);
    if I < 0 then
    begin
      Result[N] := AName;
      Inc(N);
    end;
  end;
end;

function TCalComponent.Get(const Name: string): TCalValue;
var
  I: Integer;
begin
  Result := nil;
  I := IndexOf(Name);
  if (I >= 0) and (FProps[I].Values <> nil) then
    Result := FProps[I].Values[0];
end;

function TCalComponent.GetAll(const Name: string): TCalValueArray;
var
  I: Integer;
begin
  Result := nil;
  I := IndexOf(Name);
  if I >= 0 then
    Result := Copy(FProps[I].Values);
end;

function TCalComponent.TextOf(const Name: string;
  const Default: string): string;
begin
  Result := Default;
  if Get(Name) <> nil then
    Result := Get(Name).Text;
end;

function TCalComponent.WhenOf(const Name: string): TCalWhen;
begin
  Result := SingleWhen(Name, [cwDate..cwPeriod], 'date or duration');
end;

function TCalComponent.Add(const Name: string; Value: TCalValue): TCalValue;
var
  I: Integer;
begin
  Result := Value;
  I := IndexOf(Name);
  if I < 0 then
  begin
    I := Length(FProps);
    SetLength(FProps, I + 1);
    FProps[I].Name := UpperName(Name);
  end;
  SetLength(FProps[I].Values, Length(FProps[I].Values) + 1);
  FProps[I].Values[High(FProps[I].Values)] := Value;
end;

function TCalComponent.Add(const Name, Value: string): TCalValue;
var
  AType: TCalType;
begin
  AType := TypeFor(UpperName(Name), '');
  case AType of
    { here the text is what is meant, not how a file has it }
    ctCategories: Result := TCalFields.Create([Value], ctCategories);
    ctDate, ctDateTime, ctDuration, ctPeriod, ctDateTimeList:
    begin
      Result := nil;
      Invalid('You must use datetime, date, timedelta, time or tuple (for ' +
        'periods)');
    end;
    else Result := ReadValue(AType, Value, '');
  end;
  Add(Name, Result);
end;

function TCalComponent.Add(const Name: string; Value: Integer): TCalValue;
begin
  if TypeFor(UpperName(Name), '') = ctInteger then
    Result := Add(Name, TCalInteger.Create(Value))
  else
    Result := Add(Name, IntToStr(Value));
end;

function TCalComponent.Add(const Name: string;
  const Value: TCalWhen): TCalValue;
var
  Key: string;
  AType: TCalType;
  When: TCalWhen;
begin
  Key := UpperName(Name);
  When := Value;
  if (When.Kind = cwDateTime) and ((Key = 'DTSTAMP') or (Key = 'CREATED') or
    (Key = 'LAST-MODIFIED')) then
    { RFC expects UTC for those... force value conversion. }
    When.DT := ICalZones.ToUtc(When.DT);
  case When.Kind of
    cwDate: AType := TypeFor(Key, 'DATE');
    cwTime: AType := TypeFor(Key, 'TIME');
    else AType := TypeFor(Key, '');
  end;
  case AType of
    ctDateTimeList: Result := TCalDateList.Create([When]);
    ctDate, ctDateTime, ctDuration, ctTime, ctPeriod:
      Result := TCalDateValue.Create(When, AType);
    else Exit(Add(Name, WhenText(When)));
  end;
  case When.Kind of
    cwDate: Result.Params['VALUE'] := 'DATE';
    cwTime: Result.Params['VALUE'] := 'TIME';
  end;
  Add(Name, Result);
end;

procedure TCalComponent.AddDates(const Name: string;
  const Dates: array of TCalWhen);
var
  I: Integer;
  Value: TCalDateList;
  AllDates, AllTimes: Boolean;
begin
  if TypeFor(UpperName(Name), '') <> ctDateTimeList then
  begin
    for I := 0 to High(Dates) do
      Add(Name, Dates[I]);
    Exit;
  end;
  if Length(Dates) = 0 then
    Exit;
  AllDates := True;
  AllTimes := True;
  for I := 0 to High(Dates) do
  begin
    AllDates := AllDates and (Dates[I].Kind = cwDate);
    AllTimes := AllTimes and (Dates[I].Kind = cwTime);
  end;
  Value := TCalDateList.Create(Dates);
  if AllDates then
    Value.Params['VALUE'] := 'DATE'
  else if AllTimes then
    Value.Params['VALUE'] := 'TIME';
  Add(Name, Value);
end;

function TCalComponent.AddBinary(const Name: string;
  const Bytes: TByteArray): TCalBinary;
begin
  Result := TCalBinary.Create(Bytes);
  Add(Name, Result);
end;

procedure TCalComponent.Put(const Name: string; Value: TCalValue);
var
  I, J: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
  begin
    Add(Name, Value);
    Exit;
  end;
  for J := 0 to High(FProps[I].Values) do
    if FProps[I].Values[J] <> Value then
      FProps[I].Values[J].Free;
  FProps[I].Values := TCalValueArray.Create(Value);
end;

procedure TCalComponent.Remove(const Name: string);
var
  I, J: Integer;
begin
  I := IndexOf(Name);
  if I < 0 then
    Exit;
  for J := 0 to High(FProps[I].Values) do
    FProps[I].Values[J].Free;
  Delete(FProps, I, 1);
end;

{ ---- components inside ---- }

procedure TCalComponent.AddComponent(Part: TCalComponent);
begin
  SetLength(FParts, Length(FParts) + 1);
  FParts[High(FParts)] := Part;
end;

function TCalComponent.Extract(Part: TCalComponent): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FParts) do
    if FParts[I] = Part then
    begin
      Delete(FParts, I, 1);
      Exit(True);
    end;
  Result := False;
end;

function TCalComponent.Walk(const Name: string): TCalComponentArray;
var
  Stack: TCalComponentArray;
  Top, Found, I: Integer;
  Key: string;
  Item: TCalComponent;
begin
  Result := nil;
  Key := UpperName(Name);
  Stack := nil;
  SetLength(Stack, 16);
  Stack[0] := Self;
  Top := 1;
  Found := 0;
  while Top > 0 do
  begin
    Dec(Top);
    Item := Stack[Top];
    if (Key = '') or (Item.FName = Key) then
    begin
      if Found = Length(Result) then
        SetLength(Result, Found * 2 + 8);
      Result[Found] := Item;
      Inc(Found);
    end;
    if Top + Length(Item.FParts) > Length(Stack) then
      SetLength(Stack, (Top + Length(Item.FParts)) * 2);
    for I := High(Item.FParts) downto 0 do
    begin
      Stack[Top] := Item.FParts[I];
      Inc(Top);
    end;
  end;
  SetLength(Result, Found);
end;

function TCalComponent.WithUid(const AUid: string): TCalComponentArray;
var
  Item: TCalComponent;
begin
  Result := nil;
  for Item in Walk do
    if Item.Uid = AUid then
      Insert(Item, Result, Length(Result));
end;

function TCalComponent.IsEmpty: Boolean;
begin
  Result := (FProps = nil) and (FParts = nil);
end;

{ ---- all of it ---- }

function TCalComponent.ToICal(Sorted: Boolean): string;
type
  TFrame = record
    Item: TCalComponent;
    { the place of the next component inside }
    Next: Integer;
  end;
var
  B: TStringBuilder;
  Stack: array of TFrame;
  Top: Integer;

  procedure Line(const S: string);
  begin
    if Pos(#10, S) > 0 then
      Invalid('Content line can not contain unescaped new line characters.');
    PyTypes.SBAppend(B, FoldLine(S));
    PyTypes.SBAppend(B, #13#10);
  end;

  procedure Enter(Item: TCalComponent);
  var
    Name, Params: string;
    Value: TCalValue;
  begin
    Line('BEGIN:' + EscapeText(Item.FName));
    for Name in Item.SortedNames(Sorted) do
      for Value in Item.GetAll(Name) do
      begin
        Params := Value.Params.ToICal(Sorted);
        if Params <> '' then
          Params := ';' + Params;
        Line(Name + Params + ':' + Value.ToICal);
      end;
    if Top = Length(Stack) then
      SetLength(Stack, Top * 2 + 8);
    Stack[Top].Item := Item;
    Stack[Top].Next := 0;
    Inc(Top);
  end;

begin
  Stack := nil;
  Top := 0;
  B := PyTypes.SBCreate;
  Enter(Self);
  while Top > 0 do
    if Stack[Top - 1].Next < Length(Stack[Top - 1].Item.FParts) then
    begin
      Inc(Stack[Top - 1].Next);
      Enter(Stack[Top - 1].Item.FParts[Stack[Top - 1].Next - 1]);
    end
    else
    begin
      Dec(Top);
      Line('END:' + EscapeText(Stack[Top].Item.FName));
    end;
  Result := PyTypes.SBToString(B);
end;

procedure TCalComponent.SaveToFile(const Filename: string);
var
  F: TFileStream;
  S: string;
begin
  S := ToICal;
  F := TFileStream.Create(Filename, fmCreate);
  try
    F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

function TCalComponent.SameProperties(Other: TCalComponent): Boolean;
var
  I, J: Integer;
  Theirs: TCalValueArray;
begin
  if Length(FProps) <> Length(Other.FProps) then
    Exit(False);
  for I := 0 to High(FProps) do
  begin
    if not Other.Has(FProps[I].Name) then
      Exit(False);
    Theirs := Other.GetAll(FProps[I].Name);
    if Length(Theirs) <> Length(FProps[I].Values) then
      Exit(False);
    for J := 0 to High(Theirs) do
      if not FProps[I].Values[J].SameAs(Theirs[J]) then
        Exit(False);
  end;
  Result := True;
end;

function TCalComponent.SameAs(Other: TCalComponent): Boolean;
type
  { _ComponentEqFrame }
  TFrame = record
    A, B: TCalComponent;
    Started: Boolean;
    { components in B that belong to none in A yet }
    Unmatched: TCalComponentArray;
    AIndex, Candidate: Integer;
  end;
var
  Stack: array of TFrame;
  Top: Integer;
  HasAnswer: Boolean;

  procedure Push(A, B: TCalComponent);
  begin
    if Top = Length(Stack) then
      SetLength(Stack, Top * 2 + 8);
    Stack[Top].A := A;
    Stack[Top].B := B;
    Stack[Top].Started := False;
    Stack[Top].Unmatched := nil;
    Stack[Top].AIndex := 0;
    Stack[Top].Candidate := 0;
    Inc(Top);
  end;

  procedure Answer(Same: Boolean);
  begin
    SameAs := Same;
    HasAnswer := True;
    Dec(Top);
  end;

var
  T: Integer;
begin
  Result := False;
  HasAnswer := False;
  Stack := nil;
  Top := 0;
  Push(Self, Other);
  while Top > 0 do
  begin
    T := Top - 1;
    if not Stack[T].Started then
    begin
      if (Length(Stack[T].A.FParts) <> Length(Stack[T].B.FParts)) or
        not Stack[T].A.SameProperties(Stack[T].B) then
      begin
        Answer(False);
        Continue;
      end;
      Stack[T].Started := True;
      Stack[T].Unmatched := Copy(Stack[T].B.FParts);
    end
    else if HasAnswer then
      if Result then
      begin
        Delete(Stack[T].Unmatched, Stack[T].Candidate, 1);
        Inc(Stack[T].AIndex);
        Stack[T].Candidate := 0;
      end
      else
        Inc(Stack[T].Candidate);
    HasAnswer := False;
    if Stack[T].AIndex >= Length(Stack[T].A.FParts) then
      Answer(True)
    else if Stack[T].Candidate >= Length(Stack[T].Unmatched) then
      Answer(False)
    else
      Push(Stack[T].A.FParts[Stack[T].AIndex],
        Stack[T].Unmatched[Stack[T].Candidate]);
  end;
end;

procedure TCalComponent.CopyProperties(Source: TCalComponent);
var
  I: Integer;
  Value: TCalValue;
begin
  FName := Source.FName;
  FErrors := Copy(Source.FErrors);
  for I := 0 to High(Source.FProps) do
    for Value in Source.FProps[I].Values do
      Add(Source.FProps[I].Name, Value.Clone);
end;

function TCalComponent.Clone(Recursive: Boolean): TCalComponent;
var
  From, Into: TCalComponentArray;
  I: Integer;
  Part, Fresh: TCalComponent;
begin
  Result := TCalComponentClass(ClassType).Create;
  Result.CopyProperties(Self);
  if not Recursive then
    Exit;
  From := TCalComponentArray.Create(Self);
  Into := TCalComponentArray.Create(Result);
  I := 0;
  while I <= High(From) do
  begin
    for Part in From[I].FParts do
    begin
      Fresh := TCalComponentClass(Part.ClassType).Create;
      Into[I].AddComponent(Fresh);
      Fresh.CopyProperties(Part);
      if Part.FParts <> nil then
      begin
        Insert(Part, From, Length(From));
        Insert(Fresh, Into, Length(Into));
      end;
    end;
    Inc(I);
  end;
end;

function TCalComponent.IsThunderbird: Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(FProps) do
    if Copy(FProps[I].Name, 1, 6) = 'X-MOZ-' then
      Result := True;
end;

{ The dates that a component takes place on. icalendar leaves this to other
  packages; RRule has all that is needed. }
function TCalComponent.Recurrence: TRRuleSet;
var
  Start, Date: TCalWhen;
  First: TDateTimeTz;
  Rule: TCalRecur;

  { in the zone of the start, or without one if the start has none }
  function Fitting(const When: TCalWhen): TDateTimeTz;
  begin
    Result := AsDateTime(When);
    if (Result.Tz = nil) or (First.Tz = nil) then
      Result.Tz := First.Tz;
  end;

  function MakeRule(Rule: TCalRecur): TRRule;
  var
    Plain: TCalRecur;
    Parsed: TRecurrence;
    Opts: TRRuleOptions;
    Limit: TCalWhen;
  begin
    Limit := Rule.UntilWhen;
    { dateutil is strict about the zone of UNTIL, but files are not }
    Plain := TCalRecur(Rule.Duplicate);
    try
      Plain['UNTIL'] := '';
      Parsed := RRule.RRuleStr(Plain.ToICal, First);
    finally
      Plain.Free;
    end;
    if Limit.Kind = cwNone then
      Exit(TRRule(Parsed));
    Opts := TRRule(Parsed).Options;
    Parsed.Free;
    Opts.HasUntil := True;
    Opts.UntilDate := Fitting(Limit);
    if Limit.Kind = cwDate then
      { the whole day }
      Opts.UntilDate := DateTimeTz.Make(Limit.DT.Date.Year,
        Limit.DT.Date.Month, Limit.DT.Date.Day, 23, 59, 59, 0, First.Tz);
    Result := RRule.Replace(Opts);
  end;

begin
  Start := SingleWhen('DTSTART', [cwDate, cwDateTime], 'datetime or date');
  if Start.Kind = cwNone then
    Incomplete('No DTSTART given.');
  First := Start.DT;
  Result := TRRuleSet.Create;
  try
    Result.RDate(First);
    for Rule in RRules do
      Result.RRule(MakeRule(Rule));
    for Date in GetDates(0) do
      Result.RDate(Fitting(Date));
    for Date in GetDates(1) do
      Result.ExDate(Fitting(Date));
  except
    Result.Free;
    raise;
  end;
end;

{ ---- TCalComponent: common properties ---- }

{ vBroken.__getattr__ }
procedure Broken(Value: TCalBroken; const Attribute: string);
begin
  { DOWNPORT: raise -> error code }
  raise EBrokenProperty.Create('Cannot access ''' + Attribute +
    ''' on broken property ''' + Value.PropertyName + ''' (expected ''' +
    Value.ExpectedType + '''): ' + Value.ParseError);
end;

{ create_single_property's getter }
function TCalComponent.SingleWhen(const Name: string; Kinds: TCalWhenKinds;
  const Expected: string): TCalWhen;
var
  Value: TCalValue;
  Key: string;
begin
  Result := Nothing;
  Key := UpperName(Name);
  if Count(Key) = 0 then
    Exit;
  if Count(Key) > 1 then
    Invalid('Multiple ' + Key + ' defined.');
  Value := Get(Key);
  if Value is TCalBroken then
    if Key = 'DURATION' then
      Broken(TCalBroken(Value), 'td')
    else
      Broken(TCalBroken(Value), 'dt');
  if Value is TCalDateValue then
    Result := TCalDateValue(Value).When;
  if (Result.Kind <> cwNone) and (Result.Kind in Kinds) then
    Exit;
  if Key = 'DURATION' then
    Invalid('DURATION must be a timedelta, not ' +
      ClassNames[Value.ValueType] + '.');
  Invalid(Key + ' must be either a ' + Expected + ', not ' + Value.Text +
    '.');
end;

procedure TCalComponent.PopOthers(const Name: string);
var
  Others: TStringArray;
  Other: string;
  Found: Boolean;
begin
  Others := Exclusive;
  Found := False;
  for Other in Others do
    Found := Found or (Other = Name);
  if Found then
    for Other in Others do
      if Other <> Name then
        Remove(Other);
end;

{ create_single_property's setter }
procedure TCalComponent.DateField(const Name: string; const When: TCalWhen);
begin
  if When.Kind = cwNone then
  begin
    Remove(Name);
    Exit;
  end;
  if not (When.Kind in [cwDate, cwDateTime]) then
    Invalid('Use datetime or date, not ' + WhenText(When) + '.');
  Put(Name, TCalDateValue.Create(When));
  PopOthers(Name);
end;

function TCalComponent.GetText(Index: Integer): string;
var
  AName: string;
  Value: TCalValue;
  Values: TCalValueArray;
begin
  Values := GetAll(TextFields[Index].Name);
  if TextFields[Index].Other <> '' then
    for AName in PyStr.Split(TextFields[Index].Other, ';') do
      if Values = nil then
        Values := GetAll(AName);
  if Values = nil then
    Exit(TextFields[Index].Default);
  if TextFields[Index].Languages then
    for Value in Values do
      if not Value.Params.Has('LANGUAGE') then
        Exit(Value.Text);
  Result := Values[0].Text;
end;

procedure TCalComponent.SetText(Index: Integer; const Value: string);
var
  AName: string;
begin
  Remove(TextFields[Index].Name);
  if TextFields[Index].Other <> '' then
    for AName in PyStr.Split(TextFields[Index].Other, ';') do
      Remove(AName);
  if Value = '' then
    Exit;
  Add(TextFields[Index].Name, Value);
  if TextFields[Index].Both then
    Add(TextFields[Index].Other, Value);
end;

function TCalComponent.GetTexts(Index: Integer): TStringArray;
var
  Values: TCalValueArray;
  I: Integer;
begin
  Result := nil;
  Values := GetAll(ListFields[Index]);
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I].Text;
end;

procedure TCalComponent.SetTexts(Index: Integer; const Values: TStringArray);
var
  Value: string;
  Item: TCalValue;
begin
  Remove(ListFields[Index]);
  for Value in Values do
  begin
    Item := Add(ListFields[Index], Value);
    if ListFields[Index] = 'LINK' then
      Item.Params['VALUE'] := 'URI';
  end;
end;

function TCalComponent.GetNumber(Index: Integer): Integer;
var
  Value: TCalValue;
  Digits: string;
begin
  Value := Get(NumberFields[Index]);
  if Value = nil then
    Exit(0);
  if Count(NumberFields[Index]) > 1 then
    Invalid('Multiple ' + NumberFields[Index] + ' defined.');
  if Value is TCalInteger then
    Exit(TCalInteger(Value).Value);
  Result := 0;
  if not ReadInt(Value.Text, Digits) or not TryStrToInt(Digits, Result) then
    Invalid(NumberFields[Index] + ' must be an int');
end;

procedure TCalComponent.SetNumber(Index: Integer; Value: Integer);
begin
  if Value < 0 then
    Invalid(Format('%s must be >= 0, got %d', [NumberFields[Index], Value]));
  Put(NumberFields[Index], TCalInteger.Create(Value));
end;

{ single_utc_property }
function TCalComponent.UtcField(const Name: string): TCalWhen;
var
  Value: TCalValue;
begin
  Result := Nothing;
  Value := Get(Name);
  if Value = nil then
    Exit;
  if Count(Name) > 1 then
    Invalid('Multiple ' + UpperName(Name) + ' defined.');
  if Value is TCalText then
    Result := WhenFromICal(Value.Text)
  else if Value is TCalDateValue then
    Result := TCalDateValue(Value).When;
  if not (Result.Kind in [cwDate, cwDateTime]) then
    Invalid(UpperName(Name) + ' must be a datetime in UTC, not ' +
      Value.Text);
  Result := ICalZones.ToUtc(Result.DT);
end;

function TCalComponent.GetUtc(Index: Integer): TCalWhen;
begin
  Result := UtcField(UtcFields[Index]);
end;

procedure TCalComponent.SetUtc(Index: Integer; const When: TCalWhen);
var
  Moment: TCalWhen;
begin
  if When.Kind = cwNone then
  begin
    Remove(UtcFields[Index]);
    Exit;
  end;
  if not (When.Kind in [cwDate, cwDateTime]) then
    Invalid(UtcFields[Index] + ' takes a datetime in UTC, not ' +
      WhenText(When));
  Moment := ICalZones.ToUtc(When.DT);
  Remove(UtcFields[Index]);
  Add(UtcFields[Index], Moment);
end;

function TCalComponent.GetStampOr(Index: Integer): TCalWhen;
begin
  Result := UtcField(UtcFields[Index]);
  if Result.Kind = cwNone then
    Result := DtStamp;
end;

function TCalComponent.GetDates(Index: Integer): TCalWhenArray;
var
  Value: TCalValue;
  Date: TCalWhen;
begin
  Result := nil;
  for Value in GetAll(DateListFields[Index]) do
    if Value is TCalBroken then
      Broken(TCalBroken(Value), 'dts')
    else if Value is TCalDateList then
      for Date in TCalDateList(Value).Dates do
        Insert(Date, Result, Length(Result));
end;

procedure TCalComponent.SetDates(Index: Integer; const Dates: TCalWhenArray);
begin
  Remove(DateListFields[Index]);
  AddDates(DateListFields[Index], Dates);
end;

function TCalComponent.GetDateOnly(Index: Integer): TCalWhen;
begin
  Result := SingleWhen(DateFields[Index], [cwDate, cwDateTime],
    'datetime or date');
end;

procedure TCalComponent.SetDateOnly(Index: Integer; const When: TCalWhen);
begin
  DateField(DateFields[Index], When);
end;

function TCalComponent.GetCategories: TStringArray;
var
  Value: TCalValue;
  AName: string;
begin
  Result := nil;
  for Value in GetAll('CATEGORIES') do
    if Value is TCalFields then
      for AName in TCalFields(Value).Fields do
        Insert(AName, Result, Length(Result));
end;

procedure TCalComponent.SetCategories(const Names: TStringArray);
begin
  if Names = nil then
    Remove('CATEGORIES')
  else
    Put('CATEGORIES', TCalFields.Create(Names, ctCategories));
end;

function TCalComponent.GetOrganizer: TCalAddress;
begin
  Result := nil;
  if Get('ORGANIZER') is TCalAddress then
    Result := TCalAddress(Get('ORGANIZER'));
end;

procedure TCalComponent.SetOrganizer(Address: TCalAddress);
begin
  if Address = nil then
    Remove('ORGANIZER')
  else
    Put('ORGANIZER', Address);
end;

function TCalComponent.GetDurationField: TCalWhen;
begin
  Result := SingleWhen('DURATION', [cwDuration], 'timedelta');
end;

procedure TCalComponent.SetDurationField(const When: TCalWhen);
begin
  if When.Kind = cwNone then
  begin
    Remove('DURATION');
    Exit;
  end;
  if When.Kind <> cwDuration then
    Invalid('Use timedelta, not ' + WhenText(When) + '.');
  Put('DURATION', TCalDateValue.Create(When, ctDuration));
  Remove('DTEND');
  Remove('DUE');
end;

{ Conference.from_uri }
function TCalComponent.GetConferences: TCalConferenceArray;
var
  Value: TCalValue;
  Item: TCalConference;
begin
  Result := nil;
  for Value in GetAll('CONFERENCE') do
  begin
    Item.Uri := Value.Text;
    Item.Features := Value.Params.GetList('FEATURE');
    Item.Title := Value.Params['LABEL'];
    Item.Language := Value.Params['LANGUAGE'];
    Insert(Item, Result, Length(Result));
  end;
end;

procedure TCalComponent.SetConferences(const Items: TCalConferenceArray);
var
  I: Integer;
  Value: TCalText;
begin
  Remove('CONFERENCE');
  for I := 0 to High(Items) do
  begin
    Value := TCalText.Create(Items[I].Uri, ctUri);
    if Items[I].Features <> nil then
      Value.Params.SetList('FEATURE', Items[I].Features);
    if Items[I].Title <> '' then
      Value.Params['LABEL'] := Items[I].Title;
    if Items[I].Language <> '' then
      Value.Params['LANGUAGE'] := Items[I].Language;
    Value.Params['VALUE'] := 'URI';
    Add('CONFERENCE', Value);
  end;
end;

function TCalComponent.Attendees: TCalAddressArray;
var
  Value: TCalValue;
begin
  Result := nil;
  for Value in GetAll('ATTENDEE') do
    if Value is TCalAddress then
      Insert(TCalAddress(Value), Result, Length(Result));
end;

{ Image.from_property_value }
function TCalComponent.Images: TCalImageArray;
var
  Value: TCalValue;
  Item: TCalImage;
  Kind: string;
begin
  Result := nil;
  for Value in GetAll('IMAGE') do
  begin
    Item.Uri := '';
    Item.HasData := False;
    Item.Data := nil;
    Kind := UpperCase(Value.Params['VALUE']);
    if Value is TCalBinary then
    begin
      Item.HasData := True;
      Item.Data := TCalBinary(Value).Bytes;
    end
    else if Kind = 'BINARY' then
    begin
      Item.HasData := True;
      Item.Data := ReadBinary(Value.Text);
    end
    else if (Kind = 'URI') or (Value.ValueType = ctUri) then
      Item.Uri := Value.Text
    else
      Invalid('The VALUE parameter must be URI or BINARY, not ' +
        StringX.PythonReprStr(Kind) + '.');
    Item.FmtType := Value.Params['FMTTYPE'];
    Item.AltRep := Value.Params['ALTREP'];
    Item.Display := Value.Params['DISPLAY'];
    Insert(Item, Result, Length(Result));
  end;
end;

function TCalComponent.RRules: TCalRecurArray;
var
  Value: TCalValue;
begin
  Result := nil;
  for Value in GetAll('RRULE') do
    if Value is TCalRecur then
      Insert(TCalRecur(Value), Result, Length(Result));
end;

{ ---- TCalEntry and TCalTimedEntry ---- }

{ uuid.uuid4() }
function NewUid: string;
var
  Id: TGuid;
begin
  if CreateGUID(Id) <> 0 then
    Invalid('no UID could be made');
  Result := LowerCase(Copy(GUIDToString(Id), 2, 36));
end;

procedure StampNow(Component: TCalComponent);
var
  Moment: TDateTimeTz;
begin
  Moment := DateTimeTz.Now(DateTimeTz.Utc);
  Moment.Time.Microsecond := 0;
  Component.DtStamp := Moment;
  Component.Uid := NewUid;
end;

constructor TCalEntry.CreateNew;
begin
  Create;
  StampNow(Self);
end;

function TCalEntry.AddAttendee(const Email: string;
  const CommonName: string): TCalAddress;
begin
  Result := TCalAddress.CreateEmail(Email, CommonName);
  Add('ATTENDEE', Result);
end;

function TCalEntry.Attendees: TCalAddressArray;
begin
  Result := inherited Attendees;
end;

function TCalEntry.RRules: TCalRecurArray;
begin
  Result := inherited RRules;
end;

function TCalEntry.Images: TCalImageArray;
begin
  Result := inherited Images;
end;

class function TCalTimedEntry.Exclusive: TStringArray;
begin
  Result := TStringArray.Create(FinishName, 'DURATION');
end;

{ get_start_end_duration_with_validation }
procedure TCalTimedEntry.Fields(out AStart, AFinish, ADuration: TCalWhen);
begin
  AStart := DtStart;
  AFinish := GetDateOnly(1 + Ord(FinishName = 'DUE'));
  ADuration := DurationField;
  if (ADuration.Kind <> cwNone) and (AFinish.Kind <> cwNone) then
    Invalid('Only one of ' + FinishName + ' and DURATION may be in a ' +
      Name + ', not both.');
  if (AStart.Kind = cwDate) and (ADuration.Kind <> cwNone) and
    (ADuration.Duration.Seconds <> 0) then
    Invalid('When DTSTART is a date, DURATION must be of days or weeks.');
  if (AStart.Kind <> cwNone) and (AFinish.Kind <> cwNone) and
    (AStart.Kind <> AFinish.Kind) then
    Invalid('DTSTART and ' + FinishName + ' must be of the same type, ' +
      'either date or datetime.');
end;

function TCalTimedEntry.GetStart: TCalWhen;
var
  AFinish, ADuration: TCalWhen;
begin
  Fields(Result, AFinish, ADuration);
  if Result.Kind = cwNone then
    Incomplete('No DTSTART given.');
end;

function TCalTimedEntry.GetFinish: TCalWhen;
var
  AStart, AFinish, ADuration: TCalWhen;
begin
  Fields(AStart, AFinish, ADuration);
  if AFinish.Kind <> cwNone then
    Exit(AFinish);
  if AStart.Kind = cwNone then
    Incomplete('No ' + FinishName + ' or DURATION+DTSTART given.');
  Result := AStart;
  if ADuration.Kind <> cwNone then
  begin
    { an event cannot end before it starts }
    if (Self is TCalEvent) and
      (DateTimeX.TimedeltaCompare(ADuration.Duration, Seconds(0)) <= 0) then
      Exit;
    Result := Later(AStart, ADuration.Duration);
  end
  else if (AStart.Kind = cwDate) and (Self is TCalEvent) then
    Result := Later(AStart, DateTimeX.TimedeltaMake(1));
end;

procedure TCalTimedEntry.SetFinishField(const When: TCalWhen);
begin
  DateField(FinishName, When);
end;

procedure TCalTimedEntry.ChangeDtStart(const When: TCalWhen);
begin
  DtStart := When;
end;

{ B - A }
function Between(const A, B: TCalWhen): TTimedelta;
begin
  if (A.Kind = cwDate) <> (B.Kind = cwDate) then
    Invalid('a date and a datetime cannot be subtracted');
  Result := DateTimeTz.Diff(B.DT, A.DT);
end;

function TCalTimedEntry.GetDuration: TTimedelta;
begin
  if Has('DURATION') then
    Result := DurationField.Duration
  else
    Result := Between(Start, Finish);
end;

procedure TCalTimedEntry.SetDuration(const Value: TTimedelta);
begin
  ChangeDuration(Value, clStart);
end;

function Negative(const D: TTimedelta): TTimedelta;
begin
  Result := DateTimeX.TimedeltaMulInt(D, -1);
end;

procedure TCalTimedEntry.ChangeDuration(const Value: TTimedelta;
  Locked: TCalLock);
var
  AStart: TCalWhen;
begin
  AStart := DtStart;
  if (AStart.Kind = cwDate) and (Value.Seconds <> 0) then
    Invalid('When DTSTART is a date, DURATION must be of days or weeks.');
  case Locked of
    clStart:
      if AStart.Kind = cwNone then
        Incomplete('Cannot set duration without DTSTART. Set start time ' +
          'first.');
    clFinish: DtStart := Later(Finish, Negative(Value));
    else Invalid('Locked must be clStart or clFinish');
  end;
  Remove(FinishName);
  DurationField := Value;
end;

procedure TCalTimedEntry.ChangeStart(const When: TCalWhen;
  Locked: TCalLock);
var
  Old: TTimedelta;
  AFinish: TCalWhen;
  HasLength: Boolean;
begin
  if Locked = clAuto then
    if Has('DURATION') or not Has(FinishName) then
      Locked := clDuration
    else
      Locked := clFinish;
  case Locked of
    clDuration:
    begin
      HasLength := Has('DURATION') or Has(FinishName);
      Old := Seconds(0);
      if HasLength then
        Old := Duration;
      DtStart := When;
      if HasLength then
      begin
        Remove(FinishName);
        DurationField := Old;
      end;
    end;
    clFinish:
    begin
      AFinish := Finish;
      DtStart := When;
      Remove('DURATION');
      Finish := AFinish;
    end;
    else Invalid('Locked must be clAuto, clDuration or clFinish');
  end;
end;

procedure TCalTimedEntry.ChangeFinish(const When: TCalWhen;
  Locked: TCalLock);
var
  Old: TTimedelta;
begin
  case Locked of
    clStart:
    begin
      Remove('DURATION');
      Finish := When;
    end;
    clDuration:
    begin
      Old := Duration;
      DtStart := Later(When, Negative(Old));
      Remove(FinishName);
      DurationField := Old;
    end;
    else Invalid('Locked must be clStart or clDuration');
  end;
end;

{ _validate_start_and_end }
procedure TCalTimedEntry.CheckTimes;
var
  AStart, AFinish: TCalWhen;
begin
  AStart := DtStart;
  AFinish := GetDateOnly(1 + Ord(FinishName = 'DUE'));
  if (AStart.Kind <> cwNone) and (AFinish.Kind <> cwNone) and
    (CompareWhen(AStart, AFinish) > 0) then
    Invalid('end must be after start');
end;

{ ---- events, to-dos, journals, free/busy ---- }

procedure TCalEvent.Init;
begin
  FName := 'VEVENT';
end;

class function TCalEvent.CanonicalOrder: TStringArray;
begin
  Result := TStringArray.Create('SUMMARY', 'DTSTART', 'DTEND', 'DURATION',
    'DTSTAMP', 'UID', 'RECURRENCE-ID', 'SEQUENCE', 'RRULE', 'RDATE',
    'EXDATE');
end;

class function TCalEvent.FinishName: string;
begin
  Result := 'DTEND';
end;

class function TCalEvent.IgnoresErrors: Boolean;
begin
  Result := True;
end;

procedure TCalTodo.Init;
begin
  FName := 'VTODO';
end;

class function TCalTodo.FinishName: string;
begin
  Result := 'DUE';
end;

procedure TCalJournal.Init;
begin
  FName := 'VJOURNAL';
end;

function TCalJournal.GetStart: TCalWhen;
begin
  Result := DtStart;
  if Result.Kind = cwNone then
    Incomplete('No DTSTART given.');
end;

procedure TCalJournal.SetStart(const When: TCalWhen);
begin
  DtStart := When;
end;

function TCalJournal.GetDescription: string;
begin
  Result := PyStr.Join(#13#10#13#10, Descriptions);
end;

procedure TCalJournal.SetDescription(const Value: string);
begin
  if Value = '' then
    Descriptions := nil
  else
    Descriptions := TStringArray.Create(Value);
end;

procedure TCalFreeBusy.Init;
begin
  FName := 'VFREEBUSY';
end;

constructor TCalFreeBusy.CreateNew;
begin
  Create;
  StampNow(Self);
end;

function TCalFreeBusy.GetDuration(out Value: TTimedelta): Boolean;
begin
  Value := Seconds(0);
  Result := (Start.Kind <> cwNone) and (Finish.Kind <> cwNone);
  if Result then
    Value := Between(Start, Finish);
end;

function TCalFreeBusy.Attendees: TCalAddressArray;
begin
  Result := inherited Attendees;
end;

function TCalFreeBusy.GetPeriods: TCalWhenArray;
var
  Value: TCalValue;
begin
  Result := nil;
  for Value in GetAll('FREEBUSY') do
    if Value is TCalDateValue then
      Insert(TCalDateValue(Value).When, Result, Length(Result));
end;

{ ---- alarms ---- }

procedure TCalAlarm.Init;
begin
  FName := 'VALARM';
end;

procedure TCalAlarm.Setup(const AAction: string; const ATrigger: TCalWhen);
begin
  if ATrigger.Kind = cwNone then
    Invalid(AAction + ' alarm requires a trigger');
  Action := AAction;
  Trigger := ATrigger;
end;

constructor TCalAlarm.CreateDisplay(const ADescription: string;
  const ATrigger: TCalWhen);
begin
  Create;
  if ADescription = '' then
    Invalid('DISPLAY alarm requires a description');
  Setup('DISPLAY', ATrigger);
  Description := ADescription;
end;

constructor TCalAlarm.CreateAudio(const ATrigger: TCalWhen;
  const Attach: string);
begin
  Create;
  Setup('AUDIO', ATrigger);
  if Attach <> '' then
    Add('ATTACH', Attach);
end;

constructor TCalAlarm.CreateEmail(const ASummary, ADescription: string;
  const ATrigger: TCalWhen; const Emails: array of string);
var
  I: Integer;
begin
  Create;
  if ASummary = '' then
    Invalid('EMAIL alarm requires a summary');
  if ADescription = '' then
    Invalid('EMAIL alarm requires a description');
  Setup('EMAIL', ATrigger);
  if Length(Emails) = 0 then
    Invalid('EMAIL alarm requires at least one attendee');
  Summary := ASummary;
  Description := ADescription;
  for I := 0 to High(Emails) do
    Add('ATTENDEE', TCalAddress.CreateEmail(Emails[I]));
end;

procedure TCalAlarm.Again(const Pause: TTimedelta; Times: Integer);
begin
  DurationField := Pause;
  Repetitions := Times;
end;

function TCalAlarm.GetTrigger: TCalWhen;
begin
  Result := SingleWhen('TRIGGER', [cwDateTime, cwDuration],
    'datetime or timedelta');
end;

procedure TCalAlarm.SetTrigger(const When: TCalWhen);
begin
  if When.Kind = cwNone then
  begin
    Remove('TRIGGER');
    Exit;
  end;
  if not (When.Kind in [cwDateTime, cwDuration]) then
    Invalid('Use datetime or timedelta, not ' + WhenText(When) + '.');
  Put('TRIGGER', TCalDateValue.Create(When, ctDuration));
end;

function TCalAlarm.GetTriggerRelated: string;
begin
  Result := 'START';
  if Has('TRIGGER') and Get('TRIGGER').Params.Has('RELATED') then
    Result := Get('TRIGGER').Params['RELATED'];
end;

procedure TCalAlarm.SetTriggerRelated(const Value: string);
begin
  if not Has('TRIGGER') then
    Invalid('You must set a TRIGGER before setting the RELATED parameter.');
  Get('TRIGGER').Params['RELATED'] := Value;
end;

function TCalAlarm.GetRepetitions: Integer;
var
  Value: TCalValue;
begin
  Result := 0;
  Value := Get('REPEAT');
  if Value is TCalInteger then
    Result := TCalInteger(Value).Value
  else if Value <> nil then
    Result := ReadInteger(Value.Text);
  { _clamp_repeat }
  if Result < 0 then
    Result := 0;
  if Result > cMaxAlarmRepeat then
    Result := cMaxAlarmRepeat;
end;

procedure TCalAlarm.SetRepetitions(Value: Integer);
begin
  Put('REPEAT', TCalInteger.Create(Value));
end;

function TCalAlarm.Triggers: TCalTriggers;
var
  First, Pause: TCalWhen;
  All: TCalWhenArray;
  I: Integer;
begin
  Result.FromStart := nil;
  Result.FromFinish := nil;
  Result.Absolute := nil;
  First := Trigger;
  if First.Kind = cwNone then
    Exit;
  All := TCalWhenArray.Create(First);
  Pause := DurationField;
  if Pause.Kind <> cwNone then
  begin
    SetLength(All, Repetitions + 1);
    for I := 1 to High(All) do
      if First.Kind = cwDuration then
        All[I] := DateTimeX.TimedeltaAdd(All[I - 1].Duration, Pause.Duration)
      else
        All[I] := Later(All[I - 1], Pause.Duration);
  end;
  if First.Kind = cwDateTime then
    Result.Absolute := All
  else if TriggerRelated = 'START' then
    Result.FromStart := All
  else
    Result.FromFinish := All;
end;

function TCalAlarm.Attendees: TCalAddressArray;
begin
  Result := inherited Attendees;
end;

{ ---- time zones ---- }

const
  OffsetFields: array[0..1] of string = ('TZOFFSETFROM', 'TZOFFSETTO');

procedure TCalStandard.Init;
begin
  FName := 'STANDARD';
end;

procedure TCalDaylight.Init;
begin
  FName := 'DAYLIGHT';
end;

{ a day on its own as its midnight }
function AsMoment(const When: TCalWhen): TCalWhen;
begin
  Result := When;
  if Result.Kind = cwDate then
    Result.Kind := cwDateTime;
end;

function TCalObservance.GetStart: TCalWhen;
begin
  Result := AsMoment(GetDateOnly(0));
end;

procedure TCalObservance.SetStart(const When: TCalWhen);
begin
  DateField('DTSTART', AsMoment(When));
end;

function TCalObservance.GetOffset(Index: Integer): TTimedelta;
var
  Value: TCalValue;
begin
  Value := Get(OffsetFields[Index]);
  if Value = nil then
    Incomplete('No ' + OffsetFields[Index] + ' given.');
  if Count(OffsetFields[Index]) > 1 then
    Invalid('Multiple ' + OffsetFields[Index] + ' defined.');
  if not (Value is TCalOffset) then
    Invalid(OffsetFields[Index] + ' must be either a timedelta, not ' +
      Value.Text + '.');
  Result := TCalOffset(Value).Offset;
end;

procedure TCalObservance.SetOffset(Index: Integer; const Value: TTimedelta);
begin
  Put(OffsetFields[Index], TCalOffset.Create(Value));
end;

function TCalObservance.RRules: TCalRecurArray;
begin
  Result := inherited RRules;
end;

procedure TCalTimezone.Init;
begin
  FName := 'VTIMEZONE';
end;

class function TCalTimezone.CanonicalOrder: TStringArray;
begin
  Result := TStringArray.Create('TZID');
end;

{ ZONEINFO._create_timezone }
function TCalTimezone.MakeZone: TTzInfo;
var
  Reader: TTzICal;
begin
  Reader := TTzICal.CreateText(ToICal);
  try
    Result := Reader.Get;
  finally
    Reader.Free;
  end;
end;

function TCalTimezone.ToZone(Lookup: Boolean): TTzInfo;
var
  Other: TCalTimezone;
  Part: TCalComponent;
  AName: string;
begin
  if Lookup then
  begin
    Result := ICalZones.LocateZone(TzId);
    if Result <> nil then
      Exit;
  end;
  try
    Exit(MakeZone);
  except
    on E: EArgumentException do ;
  end;
  { We might have a custom component in there.
    see https://github.com/collective/icalendar/issues/1129 }
  Other := TCalTimezone(Clone(True));
  try
    for Part in Other.Walk do
      for AName in Part.PropertyNames do
        if Copy(AName, 1, 2) = 'X-' then
          Part.Remove(AName);
    for Part in Other.Components do
      if (Part.Count('DTSTART') = 1) and
        (Part.Get('DTSTART') is TCalDateValue) and
        (TCalDateValue(Part.Get('DTSTART')).When.Kind = cwDate) then
        Part.DateField('DTSTART',
          AsMoment(TCalDateValue(Part.Get('DTSTART')).When));
    try
      Result := Other.MakeZone;
    except
      on E: EArgumentException do
        Invalid(E.Message);
    end;
  finally
    Other.Free;
  end;
end;

constructor TCalTimezone.CreateFrom(Zone: TTzInfo; const TzId: string);
begin
  CreateFrom(Zone, TzId, DateTimeX.DateCreate(1970, 1, 1),
    DateTimeX.DateCreate(2038, 1, 1));
end;

constructor TCalTimezone.CreateFrom(const TzId: string);
var
  Zone: TTzInfo;
begin
  Zone := ICalZones.LocateZone(TzId);
  if Zone = nil then
    Invalid('Unknown timezone ' + TzId + '.');
  CreateFrom(Zone, TzId);
end;

constructor TCalTimezone.CreateFrom(Zone: TTzInfo; const TzId: string;
  const FirstDate, LastDate: TDateRec);
const
  { from_tzinfo looks ahead by these, in seconds }
  Skips: array[0..14] of Int64 = (64 * 86400, 32 * 86400, 16 * 86400,
    8 * 86400, 4 * 86400, 2 * 86400, 86400, 14400, 3600, 1200, 300, 60, 20,
    5, 1);
type
  { the times at which the same change took place }
  TGroup = record
    HasFrom, Standard: Boolean;
    OffsetFrom, OffsetTo: TTimedelta;
    Name: string;
    Starts: TCalWhenArray;
  end;
var
  Groups: array of TGroup;
  Moment, Finish, Last: TDateTimeTz;
  OffsetFrom, OffsetTo, Saving: TTimedelta;
  HasFrom, Standard: Boolean;
  AName, Id: string;
  I: Integer;
  Part: TCalObservance;

  function OffsetOf(const DT: TDateTimeTz): TTimedelta;
  begin
    if not DateTimeTz.UtcOffset(DT, Result) then
      Invalid('the zone has no offset for ' + DateTimeTz.Text(DT));
  end;

  function SameDelta(const A, B: TTimedelta): Boolean;
  begin
    Result := DateTimeX.TimedeltaCompare(A, B) = 0;
  end;

  { Finish goes on in steps while the offset stays; False at the end of the
    calendar }
  function Skip(Size: Int64): Boolean;
  var
    Next: TDateTimeTz;
  begin
    try
      Next := DateTimeTz.Add(Finish, Seconds(Size));
      while SameDelta(OffsetOf(Next), OffsetTo) do
      begin
        Finish := Next;
        Next := DateTimeTz.Add(Finish, Seconds(Size));
      end;
      Result := True;
    except
      on E: EDateTimeError do
        Result := False;
    end;
  end;

  procedure Note;
  var
    G: Integer;
    Naive: TDateTimeTz;
  begin
    Naive := Moment;
    Naive.Tz := nil;
    G := 0;
    while (G <= High(Groups)) and not ((Groups[G].HasFrom = HasFrom) and
      (Groups[G].Standard = Standard) and (Groups[G].Name = AName) and
      SameDelta(Groups[G].OffsetFrom, OffsetFrom) and
      SameDelta(Groups[G].OffsetTo, OffsetTo)) do
      Inc(G);
    if G > High(Groups) then
    begin
      SetLength(Groups, G + 1);
      Groups[G].HasFrom := HasFrom;
      Groups[G].Standard := Standard;
      Groups[G].Name := AName;
      Groups[G].OffsetFrom := OffsetFrom;
      Groups[G].OffsetTo := OffsetTo;
      Groups[G].Starts := nil;
    end;
    SetLength(Groups[G].Starts, Length(Groups[G].Starts) + 1);
    Groups[G].Starts[High(Groups[G].Starts)] := Naive;
  end;

begin
  Create;
  Id := TzId;
  if (Id = '') and not ICalZones.ZoneTzId(Zone, Id) then
    Invalid('Cannot get TZID from the zone. Please set the TzId parameter.');
  Moment := DateTimeTz.Make(FirstDate.Year, FirstDate.Month, FirstDate.Day,
    0, 0, 0, 0, Zone);
  Last := DateTimeTz.Make(LastDate.Year, LastDate.Month, LastDate.Day, 0, 0,
    0, 0, Zone);
  Groups := nil;
  HasFrom := False;
  OffsetFrom := Seconds(0);
  OffsetTo := OffsetFrom;
  while DateTimeTz.Compare(Moment, Last) < 0 do
  begin
    if Groups <> nil then
    begin
      HasFrom := True;
      OffsetFrom := OffsetTo;
    end;
    Finish := Moment;
    OffsetTo := OffsetOf(Moment);
    { the last second with the same offset, in smaller and smaller steps }
    for I := 0 to High(Skips) do
      if not Skip(Skips[I]) then
        Break;
    Standard := DateTimeTz.Dst(Moment, Saving) and DeltaIsZero(Saving);
    if not DateTimeTz.TzName(Moment, AName) then
      AName := DateTimeX.TimedeltaToString(OffsetTo);
    Note;
    Moment := DateTimeTz.Add(Finish, Seconds(1));
  end;
  Add('TZID', Id);
  Add('COMMENT', 'This timezone only works from ' +
    DateTimeX.DateIsoFormat(FirstDate) + ' to ' +
    DateTimeX.DateIsoFormat(LastDate) + '.');
  for I := 0 to High(Groups) do
  begin
    if Groups[I].Standard then
      Part := TCalStandard.Create
    else
      Part := TCalDaylight.Create;
    AddComponent(Part);
    if Groups[I].HasFrom then
      Part.OffsetFrom := Groups[I].OffsetFrom
    else
      Part.OffsetFrom := Groups[I].OffsetTo;
    Part.OffsetTo := Groups[I].OffsetTo;
    Part.Add('TZNAME', Groups[I].Name);
    Part.DtStart := Groups[I].Starts[0];
    Delete(Groups[I].Starts, 0, 1);
    Part.AddDates('RDATE', Groups[I].Starts);
  end;
end;

{ ---- RFC 7953 ---- }

constructor TCalHours.CreateNew;
begin
  Create;
  StampNow(Self);
end;

{ rfc_7953_duration_property }
function TCalHours.GetDuration(out Value: TTimedelta): Boolean;
begin
  Value := DurationField.Duration;
  if not DeltaIsZero(Value) then
    Exit(True);
  Result := DtEnd.Kind <> cwNone;
  if not Result then
    Exit;
  if Start.Kind = cwNone then
    Incomplete('Cannot compute duration without start.');
  Value := Between(Start, DtEnd);
end;

{ rfc_7953_end_property }
function TCalHours.GetFinish: TCalWhen;
var
  Hours: TTimedelta;
begin
  Hours := DurationField.Duration;
  if DeltaIsZero(Hours) then
    Exit(DtEnd);
  if Start.Kind = cwNone then
    Incomplete('Cannot compute end without start.');
  Result := Later(Start, Hours);
end;

procedure TCalAvailable.Init;
begin
  FName := 'AVAILABLE';
end;

function TCalAvailable.RRules: TCalRecurArray;
begin
  Result := inherited RRules;
end;

procedure TCalAvailability.Init;
begin
  FName := 'VAVAILABILITY';
end;

class function TCalAvailability.CanonicalOrder: TStringArray;
begin
  Result := TStringArray.Create('DTSTART', 'DTEND', 'DURATION', 'DTSTAMP',
    'UID', 'SEQUENCE', 'SUMMARY', 'DESCRIPTION', 'ORGANIZER');
end;

function TCalAvailability.Available: TCalAvailableArray;
var
  Part: TCalComponent;
begin
  Result := nil;
  for Part in Walk('AVAILABLE') do
    if Part is TCalAvailable then
      Insert(TCalAvailable(Part), Result, Length(Result));
end;

{ ---- TCalendarFile ---- }

procedure TCalendarFile.Init;
begin
  FName := 'VCALENDAR';
end;

class function TCalendarFile.CanonicalOrder: TStringArray;
begin
  Result := TStringArray.Create('VERSION', 'PRODID', 'CALSCALE', 'METHOD',
    'DESCRIPTION', 'X-WR-CALDESC', 'NAME', 'X-WR-CALNAME');
end;

constructor TCalendarFile.CreateNew(const ACalendarName: string;
  const Organization: string; const Language: string);
var
  App, Lang: string;
begin
  Create;
  App := ACalendarName;
  if App = '' then
    App := 'Calendar';
  Lang := UpperCase(Language);
  if Lang = '' then
    Lang := 'EN';
  if Organization <> '' then
    ProdId := '-//' + Organization + '//' + App + '//' + Lang
  else
    ProdId := '-//Python to Pascal//ICalendar//EN';
  Version := '2.0';
  CalendarName := ACalendarName;
  Uid := NewUid;
end;

function TCalendarFile.Events: TCalEventArray;
var
  Part: TCalComponent;
begin
  Result := nil;
  for Part in Walk('VEVENT') do
    if Part is TCalEvent then
      Insert(TCalEvent(Part), Result, Length(Result));
end;

function TCalendarFile.Todos: TCalTodoArray;
var
  Part: TCalComponent;
begin
  Result := nil;
  for Part in Walk('VTODO') do
    if Part is TCalTodo then
      Insert(TCalTodo(Part), Result, Length(Result));
end;

function TCalendarFile.Journals: TCalJournalArray;
var
  Part: TCalComponent;
begin
  Result := nil;
  for Part in Walk('VJOURNAL') do
    if Part is TCalJournal then
      Insert(TCalJournal(Part), Result, Length(Result));
end;

function TCalendarFile.FreeBusy: TCalFreeBusyArray;
var
  Part: TCalComponent;
begin
  Result := nil;
  for Part in Walk('VFREEBUSY') do
    if Part is TCalFreeBusy then
      Insert(TCalFreeBusy(Part), Result, Length(Result));
end;

function TCalendarFile.Availabilities: TCalAvailabilityArray;
var
  Part: TCalComponent;
begin
  Result := nil;
  for Part in Walk('VAVAILABILITY') do
    if Part is TCalAvailability then
      Insert(TCalAvailability(Part), Result, Length(Result));
end;

function TCalendarFile.Timezones: TCalTimezoneArray;
var
  Part: TCalComponent;
begin
  Result := nil;
  for Part in Walk('VTIMEZONE') do
    if Part is TCalTimezone then
      Insert(TCalTimezone(Part), Result, Length(Result));
end;

function TCalendarFile.Images: TCalImageArray;
begin
  Result := inherited Images;
end;

function TCalendarFile.UsedTzIds: TStringArray;
var
  Part: TCalComponent;
  I: Integer;
  Value: TCalValue;
  TzId, Seen: string;
begin
  Result := nil;
  Seen := #10;
  for Part in Walk do
    for I := 0 to High(Part.FProps) do
      for Value in Part.FProps[I].Values do
      begin
        TzId := Value.Params['TZID'];
        if (TzId = '') or (Pos(#10 + TzId + #10, Seen) > 0) then
          Continue;
        Insert(TzId, Result, Length(Result));
        Seen := Seen + TzId + #10;
      end;
  Result := SortTexts(Result);
end;

function TCalendarFile.MissingTzIds: TStringArray;
var
  TzId: string;
  Zones: TCalTimezoneArray;
  Zone: TCalTimezone;
  Found: Boolean;
begin
  Result := nil;
  Zones := Timezones;
  for TzId in UsedTzIds do
  begin
    Found := TzId = 'UTC';
    for Zone in Zones do
      Found := Found or (Zone.TzId = TzId);
    if not Found then
      Insert(TzId, Result, Length(Result));
  end;
end;

procedure TCalendarFile.AddMissingTimezones;
begin
  AddMissingTimezones(DateTimeX.DateCreate(1970, 1, 1),
    DateTimeX.DateCreate(2038, 1, 1));
end;

procedure TCalendarFile.AddMissingTimezones(const FirstDate,
  LastDate: TDateRec);
var
  TzId: string;
  Place: Integer;
  Zone: TTzInfo;
begin
  Place := Length(Timezones);
  for TzId in MissingTzIds do
  begin
    Zone := ICalZones.LocateZone(TzId);
    if Zone = nil then
      Continue;
    Insert(TCalTimezone.CreateFrom(Zone, TzId, FirstDate, LastDate), FParts,
      Place);
    Inc(Place);
  end;
end;

procedure TCalendarFile.Validate;
begin
  if ProdId = '' then
    Incomplete('Calendar must have a PRODID');
  if Version = '' then
    Incomplete('Calendar must have a VERSION');
  if FParts = nil then
    Incomplete('Calendar must contain at least one component (event, ' +
      'todo, etc.)');
end;

function TCalendarFile.GetRefreshInterval: TCalWhen;
begin
  Result := SingleWhen('REFRESH-INTERVAL', [cwDuration], 'timedelta');
end;

procedure TCalendarFile.SetRefreshInterval(const When: TCalWhen);
begin
  if not (When.Kind in [cwNone, cwDuration]) then
    Invalid('REFRESH-INTERVAL must be either a positive timedelta, or ' +
      'None to delete it.');
  if (When.Kind = cwDuration) and
    (DateTimeX.TimedeltaCompare(When.Duration, Seconds(0)) <= 0) then
    Invalid('REFRESH-INTERVAL must be a positive timedelta.');
  Remove('REFRESH-INTERVAL');
  if When.Kind = cwDuration then
    Add('REFRESH-INTERVAL', When).Params['VALUE'] := 'DURATION';
end;

{ ---- parser/ical/component.py and calendar.py ---- }

type
  TReader = class
  private
    FStack, FDone: TCalComponentArray;
    function Top: TCalComponent;
    procedure Finish(const Name: string);
    procedure ReadLine(const Line: string);
    procedure ReadProperty(const Name: string; Params: TCalParameters;
      const Raw: string);
    procedure ReadOne(const Name: string; Params: TCalParameters;
      const Value: string);
    { a time zone stands behind something that may use it }
    function LateZones: Boolean;
    procedure Clear;
  public
    destructor Destroy; override;
    procedure Read(const Lines: TStringArray);
    { from now on, the components belong to the caller }
    function Take: TCalComponentArray;
  end;

destructor TReader.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TReader.Clear;
var
  Item: TCalComponent;
begin
  for Item in FStack do
    Item.Free;
  for Item in FDone do
    Item.Free;
  FStack := nil;
  FDone := nil;
end;

function TReader.Take: TCalComponentArray;
begin
  Result := FDone;
  FDone := nil;
end;

function TReader.Top: TCalComponent;
begin
  Result := nil;
  if FStack <> nil then
    Result := FStack[High(FStack)];
end;

procedure TReader.Finish(const Name: string);
var
  Item: TCalComponent;
  Id: string;
begin
  if FStack = nil then
    Invalid('END encountered without an accompanying BEGIN!');
  Item := Top;
  SetLength(FStack, Length(FStack) - 1);
  if FStack = nil then
    Insert(Item, FDone, Length(FDone))
  else
    Top.AddComponent(Item);
  if (UpperName(Name) <> 'VTIMEZONE') or not (Item is TCalTimezone) or
    not Item.Has('TZID') then
    Exit;
  { cache_timezone_component }
  Id := TCalTimezone(Item).TzId;
  if ICalZones.NeedsZone(Id) then
    ICalZones.RememberZone(Id, TCalTimezone(Item).ToZone(False));
end;

procedure TReader.ReadLine(const Line: string);
var
  Name, Raw: string;
  Params: TCalParameters;
begin
  Params := TCalParameters.Create;
  try
    try
      SplitLine(Line, Name, Params, Raw);
    except
      on E: ECalendarError do
      begin
        { if unable to parse a line within a component that ignores
          exceptions, mark the component as broken and skip the line.
          otherwise raise. }
        if (Top = nil) or not Top.IgnoresErrors then
          raise;
        Top.AddError('', E.Message);
        Exit;
      end;
    end;
    Name := UpperName(Name);
    if Name = 'BEGIN' then
      Insert(NewComponent(UnescapeText(Raw)), FStack, Length(FStack))
    else if Name = 'END' then
      Finish(UnescapeText(Raw))
    else
      ReadProperty(Name, Params, Raw);
  finally
    Params.Free;
  end;
end;

procedure TReader.ReadProperty(const Name: string; Params: TCalParameters;
  const Raw: string);
var
  Item: string;
  Value: TCalValue;
begin
  if Top = nil then
  begin
    { only accept X-COMMENT at the end of the .ics file
      ignore these components in parsing }
    if Name = 'X-COMMENT' then
      Exit;
    Invalid('Property "' + Name + '" does not have a parent component.');
  end;
  case Name of
    'CATEGORIES':
    begin
      Value := TCalFields.Create(SplitUnescaped(Raw, ','), ctCategories);
      Value.Params.Assign(Params);
      Top.Add(Name, Value);
    end;
    'FREEBUSY':
      for Item in PyStr.Split(UnescapeText(Raw), ',') do
        ReadOne(Name, Params, Item);
    else
      { Workaround broken ICS files with empty RDATE }
      if (Name = 'RDATE') and (Raw = '') then
        Exit;
      if TypeFor(Name, Params['VALUE']) = ctUnknown then
        ReadOne(Name, Params, Raw)
      else
        ReadOne(Name, Params, UnescapeText(Raw));
  end;
end;

procedure TReader.ReadOne(const Name: string; Params: TCalParameters;
  const Value: string);
var
  AType: TCalType;
  TzId: string;
  Parsed: TCalValue;
begin
  AType := TypeFor(Name, Params['VALUE']);
  TzId := '';
  case Name of
    'DTSTART', 'DTEND', 'RECURRENCE-ID', 'DUE', 'RDATE', 'EXDATE':
      TzId := Params['TZID'];
  end;
  try
    Parsed := ReadValue(AType, Value, TzId);
  except
    { other units have their own errors for dates }
    on E: EArgumentException do
    begin
      if not Top.IgnoresErrors and (Copy(Name, 1, 2) <> 'X-') then
        raise;
      Top.AddError(Name, E.Message);
      Parsed := TCalBroken.Create(Value, ClassNames[AType], Name,
        E.Message);
    end;
  end;
  Parsed.Params.Assign(Params);
  Top.Add(Name, Parsed);
end;

function TReader.LateZones: Boolean;
var
  Item, Part: TCalComponent;
  ZonesOnly: Boolean;
begin
  ZonesOnly := True;
  for Item in FDone do
    for Part in Item.FParts do
      if not (Part is TCalTimezone) then
        ZonesOnly := False
      else if not ZonesOnly then
        Exit(True);
  Result := False;
end;

procedure TReader.Read(const Lines: TStringArray);
var
  Line: string;
begin
  for Line in Lines do
    ReadLine(Line);
  if not LateZones then
    Exit;
  { now all zones are known }
  Clear;
  for Line in Lines do
    ReadLine(Line);
end;

{ to_unicode: a mark at the start goes away, and what is not UTF-8 becomes
  the character for that }
function CleanText(const S: string): string;
var
  Bytes: TByteArray;
begin
  Result := S;
  if Copy(Result, 1, 3) = #$EF#$BB#$BF then
    Delete(Result, 1, 3);
  if PyStr.IsAscii(Result) then
    Exit;
  Bytes := nil;
  SetLength(Bytes, Length(Result));
  Move(Result[1], Bytes[0], Length(Result));
  Result := Codecs.CodecDecodeBytes(Bytes, 'utf-8', 'replace');
end;

function ParseAll(const S: string): TCalComponentArray;
var
  Reader: TReader;
begin
  Reader := TReader.Create;
  try
    try
      Reader.Read(UnfoldLines(CleanText(S)));
    except
      { DOWNPORT: raise -> error code }
      on E: ECalendarError do
        raise;
      { the units for dates and zones have errors of their own }
      on E: EArgumentException do
        raise EInvalidCalendar.Create(E.Message);
    end;
    Result := Reader.Take;
  finally
    Reader.Free;
  end;
end;

{ _format_error }
function WithInput(const Msg, S: string): string;
const
  cMore = '[...]';
var
  Room: Integer;
begin
  { there are three characters more in the error, ie. ' ' x2 and a ':' }
  Room := 97 - Length(Msg) - Length(cMore);
  if PyStr.Len(S) > Room then
    Result := Msg + ': ' + PyStr.Slice(S, 0, Room) + ' ' + cMore
  else
    Result := Msg + ': ' + S;
end;

function Parse(const S: string): TCalComponent;
var
  All: TCalComponentArray;
  Item: TCalComponent;
begin
  All := ParseAll(S);
  if Length(All) = 1 then
    Exit(All[0]);
  for Item in All do
    Item.Free;
  Result := nil;
  if All = nil then
    Invalid(WithInput('Found no components where exactly one is required',
      S));
  Invalid(WithInput('Found multiple components where only one is allowed',
    S));
end;

function ParseCalendar(const S: string): TCalendarFile;
var
  Item: TCalComponent;
  Name: string;
begin
  Item := Parse(S);
  if Item is TCalendarFile then
    Exit(TCalendarFile(Item));
  Name := Item.Name;
  Item.Free;
  Result := nil;
  Invalid('Found a ' + Name + ' where a VCALENDAR is required');
end;

function LoadCalendar(const Filename: string): TCalendarFile;
var
  F: TFileStream;
  S: string;
begin
  S := '';
  F := TFileStream.Create(Filename, fmOpenRead or fmShareDenyNone);
  try
    SetLength(S, F.Size);
    if S <> '' then
      F.ReadBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
  Result := ParseCalendar(S);
end;

end.
