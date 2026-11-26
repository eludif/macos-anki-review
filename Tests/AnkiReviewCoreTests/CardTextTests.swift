@testable import AnkiReviewCore
import Testing

@Suite struct CardTextTests {
    @Test func stripsTagsAndCollapsesWhitespace() {
        #expect(CardText.plain("<div>Hello   <b>world</b></div><div>second</div>") == "Hello world\nsecond")
    }

    @Test func hidesScriptsStylesAndSounds() {
        let html = "<style>.card{color:red}</style>Front[sound:a.mp3]<script>alert(1)</script>"
        #expect(CardText.plain(html) == "Front")
    }

    @Test func lineBreaks() {
        #expect(CardText.plain("one<br>two<br/>three<p>four</p>") == "one\ntwo\nthree\nfour")
    }

    @Test func decodesEntities() {
        #expect(CardText.plain("a &amp; b &lt;c&gt; &#233; &#x4E2D; &bogus;") == "a & b <c> é 中 &bogus;")
    }

    @Test func dropsComments() {
        #expect(CardText.plain("x<!-- <div>hidden</div> -->y") == "xy")
    }

    @Test func keepsOnlyAnswer() {
        let answer = "<style>s</style>Question<hr id=answer>Answer"
        #expect(CardText.plain(CardText.answerOnly(answer)) == "Answer")
        #expect(CardText.answerOnly("<HR ID=\"answer\" class=x>B") == "B")
        #expect(CardText.answerOnly("No rule") == "No rule")
    }
}
