###
# This source code is licensed under the terms of the
# GNU Affero General Public License found in the LICENSE file in
# the root directory of this source tree.
#
# Copyright (c) 2021-present Kaleidos INC
###

describe "tgWysiwygService", ->
    provide = null
    mocks = {}
    wysiwygService = null
    conversion = null

    _mockProjectService = () ->
        mocks.projectService = {
            project: Immutable.Map({
                id: 1,
                slug: "test-project"
            })
        }

        provide.value "tgProjectService", mocks.projectService

    _mockAttachmentsFullService = () ->
        mocks.attachmentsFullService = {
            attachments: Immutable.List()
        }

        provide.value "tgAttachmentsFullService", mocks.attachmentsFullService

    _mockAttachmentsService = () ->
        mocks.attachmentsService = {
            get: sinon.stub()
        }

        provide.value "tgAttachmentsService", mocks.attachmentsService

    _mocks = () ->
        module (_$provide_) ->
            provide = _$provide_

            _mockProjectService()
            _mockAttachmentsFullService()
            _mockAttachmentsService()

            return null

    beforeEach ->
        conversion = {
            setUp: sinon.stub(),
            toHtml: sinon.stub(),
            toMarkdown: sinon.stub()
        }

        window.angularDataConversion = sinon.stub().returns(conversion)

        module "taigaComponents"

        _mocks()

        inject (_tgWysiwygService_) ->
            wysiwygService = _tgWysiwygService_

    afterEach ->
        delete window.angularDataConversion

    it "keeps checklist markers as markdown list items after html conversion", () ->
        conversion.toMarkdown.returns("[ ] entry 1\n[x] entry 2")

        result = wysiwygService.getMarkdown("<ul class=\"todo-list\"></ul>")

        expect(result).to.be.equal("- [ ] entry 1\n- [x] entry 2")

    it "keeps escaped checklist markers as markdown list items after html conversion", () ->
        conversion.toMarkdown.returns("\\[ ] entry 1\n\\[x] entry 2")

        result = wysiwygService.getMarkdown("<ul class=\"todo-list\"></ul>")

        expect(result).to.be.equal("- [ ] entry 1\n- [x] entry 2")

    it "normalizes todo list html when checkbox input is a direct list item child", () ->
        conversion.toMarkdown = sinon.stub().callsFake (html) ->
            expect(html).to.contain("[ ] entry 1")
            expect(html).to.not.contain("<input")
            return "[ ] entry 1"

        result = wysiwygService.getMarkdown("<ul class=\"todo-list\"><li><input type=\"checkbox\">entry 1</li></ul>")

        expect(result).to.be.equal("- [ ] entry 1")

    it "normalizes already broken checklist markdown before rendering html", () ->
        conversion.toHtml.returns("<html></html>")

        wysiwygService.getHTML("[ ] entry 1\n    [x] entry 2")

        expect(conversion.toHtml).to.have.been.calledWith("- [ ] entry 1\n    - [x] entry 2")

    it "normalizes escaped checklist markers before rendering html", () ->
        conversion.toHtml.returns("<html></html>")

        wysiwygService.getHTML("- \\[ ] entry 1")

        expect(conversion.toHtml).to.have.been.calledWith("- [ ] entry 1")

    it "keeps raw html for markdown refresh round-trips", () ->
        conversion.toHtml.returns("<ul><li><p>[ ] First level</p><ul><li>[ ] Second level</li></ul></li></ul>")

        result = wysiwygService.markdownToHTML("- [ ] First level\n  - [ ] Second level")

        expect(result).to.contain("[ ] First level")
        expect(result).to.contain("[ ] Second level")
        expect(result).to.not.contain("<input")

    it "renders task list markdown as checkbox html", () ->
        conversion.toHtml.returns("<ul><li>[ ] entry 1</li><li>[x] entry 2</li></ul>")

        result = wysiwygService.getHTML("- [ ] entry 1\n- [x] entry 2")

        expect(result).to.contain("<input type=\"checkbox\">entry 1")
        expect(result).to.contain("<input type=\"checkbox\" checked=\"checked\">entry 2")
        expect(result).to.not.contain("[ ]")
        expect(result).to.not.contain("[x]")

    it "renders task list markdown when list text is wrapped in a paragraph", () ->
        conversion.toHtml.returns("<ul><li><p>[ ] First level</p><ul><li>[ ] Second level</li></ul></li></ul>")

        result = wysiwygService.getHTML("- [ ] First level\n  - [ ] Second level")

        expect(result).to.contain("<p><input type=\"checkbox\">First level</p>")
        expect(result).to.contain("<li class=\"todo-list__item\"><input type=\"checkbox\">Second level</li>")
        expect(result).to.not.contain("[ ]")

    it "renders editor task list html with checkbox at the start of list item", () ->
        conversion.toHtml.returns("<ul><li><p>[ ] First level</p><ul><li>[ ] Second level</li></ul></li></ul>")

        result = wysiwygService.getEditorHTML("- [ ] First level\n  - [ ] Second level")

        expect(result).to.contain("<li><input type=\"checkbox\">First level<ul class=\"todo-list\">")
        expect(result).to.contain("<li><input type=\"checkbox\">Second level</li>")
        expect(result).to.not.contain("<p>")
        expect(result).to.not.contain("[ ]")

    it "renders escaped task list markdown markers as checkbox html", () ->
        conversion.toHtml.returns("<ul><li>\\[ ] entry 1</li></ul>")

        result = wysiwygService.getHTML("- \\[ ] entry 1")

        expect(result).to.contain("<input type=\"checkbox\">entry 1")
        expect(result).to.not.contain("\\[ ]")

    it "does not round-trip markdown through html when there are no attachment refresh tokens", (done) ->
        markdown = "- [ ] entry 1"

        wysiwygService.refreshAttachmentURLFromMarkdown(markdown).then (result) ->
            expect(result).to.be.equal(markdown)
            expect(conversion.toHtml).to.not.have.been.called
            expect(conversion.toMarkdown).to.not.have.been.called
            done()
