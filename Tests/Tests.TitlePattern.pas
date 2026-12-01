unit Tests.TitlePattern;

interface

uses
    DUnitX.TestFramework,
    Common.TitlePattern
    ;

type
    [TestFixture]
    TTitlePatternTests = class(TObject)
    public
        [Test]
        procedure Contains_EscapesRegexMetacharacters;
        [Test]
        procedure StartsWith_AnchorsAtBeginning;
        [Test]
        procedure EndsWith_AnchorsAtEnd;
        [Test]
        procedure Exact_AnchorsBothSides;
        [Test]
        procedure Wildcard_ConvertsStarsAndQuestions;
        [Test]
        procedure Wildcard_EscapesDot;
        [Test]
        procedure Regex_ReturnsTextAsIs;
    end;

implementation

uses
    System.RegularExpressions
    ;

procedure TTitlePatternTests.Contains_EscapesRegexMetacharacters;
begin
    Assert.AreEqual('.*prod\.db.*',
        TTitlePattern.Build('prod.db', pmContains));
end;

procedure TTitlePatternTests.StartsWith_AnchorsAtBeginning;
begin
    Assert.AreEqual('^prod', TTitlePattern.Build('prod', pmStartsWith));
end;

procedure TTitlePatternTests.EndsWith_AnchorsAtEnd;
begin
    Assert.AreEqual('prod$', TTitlePattern.Build('prod', pmEndsWith));
end;

procedure TTitlePatternTests.Exact_AnchorsBothSides;
begin
    Assert.AreEqual('^prod$', TTitlePattern.Build('prod', pmExact));
end;

procedure TTitlePatternTests.Wildcard_ConvertsStarsAndQuestions;
begin
    Assert.AreEqual('.*prod.', TTitlePattern.Build('*prod?', pmWildcard));
end;

procedure TTitlePatternTests.Wildcard_EscapesDot;
begin
    Assert.AreEqual('prod\.db', TTitlePattern.WildcardToRegex('prod.db'));
end;

procedure TTitlePatternTests.Regex_ReturnsTextAsIs;
begin
    Assert.AreEqual('^prod.*$', TTitlePattern.Build('^prod.*$', pmRegex));
end;

end.
