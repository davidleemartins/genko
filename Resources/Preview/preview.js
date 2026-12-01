// Genko preview: swaps in new content without reloading the page, renders
// math with KaTeX, and reports where each block sits so the app can keep the
// preview scrolled in step with the editor.
(function () {
  "use strict";

  var rawBlocks = [];
  var postPending = false;

  function content() {
    return document.getElementById("content");
  }

  function send(message) {
    var handlers = window.webkit && window.webkit.messageHandlers;
    if (handlers && handlers.genko) {
      handlers.genko.postMessage(message);
    }
  }

  function renderMath(root) {
    if (!window.katex) return;
    var nodes = root.classList && root.classList.contains("math") ? [root] : root.querySelectorAll(".math");
    Array.prototype.forEach.call(nodes, function (node) {
      var tex = node.textContent;
      try {
        window.katex.render(tex, node, {
          displayMode: node.classList.contains("math-display"),
          throwOnError: false
        });
      } catch (error) {
        node.textContent = tex;
      }
    });
  }

  function blockPositions() {
    var blocks = [];
    var scrollTop = window.scrollY;
    Array.prototype.forEach.call(content().children, function (element) {
      var sourcePos = element.getAttribute("data-sourcepos");
      if (!sourcePos) return;
      var rect = element.getBoundingClientRect();
      blocks.push([sourcePos, rect.top + scrollTop, rect.height]);
    });
    return blocks;
  }

  function schedulePositions() {
    if (postPending) return;
    postPending = true;
    window.requestAnimationFrame(function () {
      postPending = false;
      send({ blocks: blockPositions() });
    });
  }

  function update(html) {
    var root = content();
    var template = document.createElement("template");
    template.innerHTML = html;
    var fresh = Array.prototype.slice.call(template.content.children);
    var freshRaw = fresh.map(function (element) { return element.outerHTML; });

    // Text nodes between blocks are only whitespace. Drop them.
    Array.prototype.slice.call(root.childNodes).forEach(function (node) {
      if (node.nodeType !== Node.ELEMENT_NODE) root.removeChild(node);
    });

    var old = Array.prototype.slice.call(root.children);
    for (var i = 0; i < fresh.length; i++) {
      if (i < old.length) {
        if (rawBlocks[i] !== freshRaw[i]) {
          root.replaceChild(fresh[i], old[i]);
          renderMath(fresh[i]);
        }
      } else {
        root.appendChild(fresh[i]);
        renderMath(fresh[i]);
      }
    }
    for (var j = fresh.length; j < old.length; j++) {
      root.removeChild(old[j]);
    }
    rawBlocks = freshRaw;
    schedulePositions();
  }

  function setTheme(name) {
    document.documentElement.setAttribute("data-theme", name);
    schedulePositions();
  }

  function scrollToOffset(y) {
    window.scrollTo(0, Math.max(0, y));
  }

  window.genko = {
    update: update,
    setTheme: setTheme,
    scrollTo: scrollToOffset
  };

  // Images and fonts change block heights when they finish loading.
  document.addEventListener("load", function (event) {
    if (event.target && event.target.tagName === "IMG") schedulePositions();
  }, true);
  window.addEventListener("resize", schedulePositions);
  if (document.fonts && document.fonts.addEventListener) {
    document.fonts.addEventListener("loadingdone", schedulePositions);
  }
  document.addEventListener("DOMContentLoaded", function () {
    send({ ready: true });
  });
})();
