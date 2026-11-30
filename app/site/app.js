// Fills the "served by task" badge from /task.json, which the container writes at startup.
(function () {
  "use strict";

  var badge = document.getElementById("badge");

  function colourFor(id) {
    var hex = (id || "").replace(/[^0-9a-f]/gi, "").slice(0, 6);
    return hex.length === 6 ? "#" + hex : "#64748b";
  }

  fetch("/task.json", { cache: "no-store" })
    .then(function (r) {
      if (!r.ok) throw new Error(r.status);
      return r.json();
    })
    .then(function (t) {
      document.getElementById("badge-task").textContent = (t.task || "unknown").slice(0, 12);
      document.getElementById("badge-az").textContent = t.az || "unknown";
      document.getElementById("badge-build").textContent = t.build || "dev";
      document.getElementById("badge-dot").style.background = colourFor(t.task);
      badge.title = "Full task ID: " + t.task + "\nPrivate IP: " + t.ip + "\nStarted: " + t.started;
      badge.hidden = false;
    })
    .catch(function () {
      // Not running in ECS (or file missing) - just leave the badge hidden.
    });
})();
