###
# This source code is licensed under the terms of the
# GNU Affero General Public License found in the LICENSE file in
# the root directory of this source tree.
#
# Copyright (c) 2021-present Kaleidos INC
###

class WysiwygService
    @.$inject = [
        "tgProjectService",
        "tgAttachmentsFullService",
        "tgAttachmentsService",
        "$sce"
    ]

    constructor: (@projectService, @attachmentsFullService, @attachmentsService, @sce) ->
        @.projectDataConversion = {}
        # prevent duplicate calls to the same attachment
        @.cache = {}

    getMarkdown: (html) ->
        projectId = @projectService.project.get('id')

        if !@.projectDataConversion[projectId]
            @.dataConversion = window.angularDataConversion()
            @.dataConversion.setUp(@projectService.project.get('slug'))
            @.projectDataConversion[projectId] = @.dataConversion

        markdown = @.projectDataConversion[projectId].toMarkdown(@.normalizeTodoLists(html))

        return @.cleanMarkdown(markdown)

    normalizeTodoLists: (html) ->
        return html if !html || html.indexOf('todo-list') == -1

        wrapper = document.createElement('div')
        wrapper.innerHTML = html

        wrapper.querySelectorAll('ul.todo-list > li').forEach (item) ->
            label = null

            _.each item.children, (child) ->
                if child.tagName == 'LABEL' && child.classList.contains('todo-list__label')
                    label = child

            input = if label then label.querySelector('input[type="checkbox"]') else null

            if !input
                _.each item.children, (child) ->
                    if !input && child.tagName == 'INPUT' && child.getAttribute('type') == 'checkbox'
                        input = child

            return if !input

            marker = if input.checked || input.hasAttribute('checked') then '[x] ' else '[ ] '
            markerReference = label || input
            item.insertBefore(document.createTextNode(marker), markerReference)

            if label
                _.each Array.prototype.slice.call(label.childNodes), (child) ->
                    return if child == input
                    return if child.nodeType == 3 && !child.nodeValue.trim()

                    if child.nodeType == 1 && child.classList.contains('todo-list__label__description')
                        while child.firstChild
                            item.insertBefore(child.firstChild, label)
                    else
                        item.insertBefore(child, label)

                item.removeChild(label)
            else
                item.removeChild(input)

            _.each Array.prototype.slice.call(item.children), (child) ->
                if child.tagName == 'UL' && child.classList.contains('todo-list')
                    item.insertBefore(document.createElement('p'), child)

        return wrapper.innerHTML

    cleanMarkdown: (markdown) ->
        return markdown if !markdown

        return @.normalizeMarkdownTodoLists(markdown)
            .replace(/\n\s*<!-- -->\s*/g, '\n')
            .replace(/\n{3,}/g, '\n\n')

    normalizeMarkdownTodoLists: (markdown) ->
        return markdown if !markdown

        return markdown
            .replace(/^(\s*-\s+)\\(\[[ xX]\])(?=\s+)/gm, '$1$2')
            .replace(/^(\s*)\\(\[[ xX]\])(?=\s+)/gm, '$1- $2')
            .replace(/^(\s*)(\[[ xX]\])(?=\s+)/gm, '$1- $2')

    getHTML: (text) ->
        return "" if !text || !text.length

        html = @.markdownToHTML(text)

        return @.renderReadTodoLists(html)

    getEditorHTML: (text) ->
        return "" if !text || !text.length

        html = @.markdownToHTML(text)

        return @.renderEditorTodoLists(html)

    markdownToHTML: (text) ->
        projectId = @projectService.project.get('id')

        if !@.projectDataConversion[projectId]
            @.dataConversion = window.angularDataConversion()
            @.dataConversion.setUp(@projectService.project.get('slug'))
            @.projectDataConversion[projectId] = @.dataConversion

        return @.projectDataConversion[projectId].toHtml(@.normalizeMarkdownTodoLists(text))

    renderReadTodoLists: (html) ->
        return html if !html || (html.indexOf('[') == -1)

        wrapper = document.createElement('div')
        wrapper.innerHTML = html

        @.replaceMarkdownTodoMarkers wrapper, (item, firstNode, checked) ->
            input = document.createElement('input')
            input.setAttribute('type', 'checkbox')

            if checked
                input.setAttribute('checked', 'checked')

            firstNode.parentNode.insertBefore(input, firstNode)
            item.classList.add('todo-list__item')

            if item.parentNode && item.parentNode.tagName == 'UL'
                item.parentNode.classList.add('todo-list')

        return wrapper.innerHTML

    renderEditorTodoLists: (html) ->
        return html if !html || (html.indexOf('[') == -1)

        wrapper = document.createElement('div')
        wrapper.innerHTML = html

        @.replaceMarkdownTodoMarkers wrapper, (item, firstNode, checked) ->
            input = document.createElement('input')
            input.setAttribute('type', 'checkbox')

            if checked
                input.setAttribute('checked', 'checked')

            if firstNode.parentNode == item
                item.insertBefore(input, firstNode)
            else
                markerContainer = firstNode.parentNode
                item.insertBefore(input, markerContainer)

                while markerContainer.firstChild
                    item.insertBefore(markerContainer.firstChild, markerContainer)

                item.removeChild(markerContainer)

            if item.parentNode && item.parentNode.tagName == 'UL'
                item.parentNode.classList.add('todo-list')

        return wrapper.innerHTML

    replaceMarkdownTodoMarkers: (wrapper, callback) ->
        wrapper.querySelectorAll('li').forEach (item) ->
            firstNode = null

            _.each item.childNodes, (child) ->
                if !firstNode && child.nodeType == 3 && child.nodeValue.trim()
                    firstNode = child

                if !firstNode && child.nodeType == 1 && child.tagName == 'P'
                    _.each child.childNodes, (pChild) ->
                        if !firstNode && pChild.nodeType == 3 && pChild.nodeValue.trim()
                            firstNode = pChild

            return if !firstNode

            match = firstNode.nodeValue.match(/^(\s*)\\?\[([ xX])\]\s+/)
            return if !match

            checked = match[2].toLowerCase() == 'x'
            firstNode.nodeValue = firstNode.nodeValue.replace(/^(\s*)\\?\[[ xX]\]\s+/, '$1')

            callback(item, firstNode, checked)


    getAttachmentData: (tokens) ->
        return @attachmentsService.get(tokens[0], tokens[1]).then (response) => response.data.url

    getCachedAttachment: (tokens) ->
        attachmentId = parseInt(tokens[1], 10)

        attachments = @attachmentsFullService.attachments.toJS()
        attachment = attachments.find (attachment) => attachment.file.id == attachmentId

        if attachment
            return Promise.resolve(attachment.file.url)
        else
            cache_key = tokens[0] + tokens[1]
            cached_result = @.cache[cache_key]

            if cached_result
                return Promise.resolve(cached_result)
            else
                return @.getAttachmentData(tokens).then (url) =>
                    @.cache[cache_key] = url
                    return url

    relativePaths: (html) ->
        el = document.createElement('html')

        window._extraValidHtmlElments = {input: true}
        window._extraValidAttrs = {checked: true}

        el.innerHTML = @sce.getTrustedHtml(html) || ''

        el.querySelectorAll('a').forEach (link) =>
            href = link.getAttribute('href')

            if href && !href.startsWith('http') && !href.startsWith('/') && !link.classList.contains('mention')
                currentHref = window.location.href.slice(
                    0,
                    window.location.href.lastIndexOf('/') + 1
                );

                if !currentHref.endsWith('/')
                    currentHref = currentHref + '/'

                newHref = currentHref + link.getAttribute('href')
                link.removeAttribute('rel')
                link.removeAttribute('target')

                link.setAttribute('href', newHref)

            if href.startsWith('project') && link.classList.contains('mention')
                link.removeAttribute('rel')
                link.removeAttribute('target')

        return el.innerHTML

    refreshAttachmentURLFromMarkdown: (markdown) ->
        return Promise.resolve(markdown) if !markdown || markdown.indexOf('#_taiga-refresh=') == -1

        html = @.markdownToHTML(markdown)

        return @.refreshAttachmentURL(html).then (html) =>
            return @.getMarkdown(html)

    refreshAttachmentURL: (html) ->
        el = document.createElement('html')

        window._extraValidHtmlElments = {input: true}
        window._extraValidAttrs = {checked: true}

        el.innerHTML = @sce.getTrustedHtml(html) || ''
        regex = /#_taiga-refresh=([a-zA-Z]*\:\d+)/

        links = {
            "elements": el.querySelectorAll('a'),
            "attr": "href",
        }
        images = {
            "elements": el.querySelectorAll('img'),
            "attr": "src",
        }

        promises = []
        _.map [links, images], (tag) =>
            _.map tag.elements, (e) =>
                attrValue = e.getAttribute(tag.attr)

                if attrValue && attrValue.indexOf && attrValue.indexOf('#_taiga-refresh=') != -1
                    match = attrValue.match(regex)
                    if match && match.length == 2
                        tokens = match[1].split(":")

                        promise = @.getCachedAttachment(tokens)
                        .then (url) =>
                            e.setAttribute(tag.attr, url)
                        .catch () =>
                            console.warn('attachment ref not found', attrValue)

                        promises.push(promise)

        Promise.all(promises).then ->
            return el.innerHTML

angular.module("taigaComponents")
    .service("tgWysiwygService", WysiwygService)
