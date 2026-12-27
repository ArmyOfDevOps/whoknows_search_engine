// Sends the login, register and change password forms to the JSON API,
// then goes to the next page or shows an error message.
document.querySelectorAll("form[data-next]").forEach((form) => {
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    let message;
    try {
      const response = await fetch(form.action, {
        method: "POST",
        body: new URLSearchParams(new FormData(form)),
      });
      if (response.ok) {
        window.location.href = form.dataset.next;
        return;
      }
      const body = await response.json();
      message = body.message || body.detail.map((d) => `${d.loc.at(-1)}: ${d.msg}`).join(", ");
    } catch {
      // No answer at all, or an error page that is not JSON
      message = "Something went wrong. Please try again in a moment.";
    }
    const error = form.parentElement.querySelector(".form-error");
    error.innerHTML = "<strong>Error:</strong> ";
    error.append(message);
    error.hidden = false;
  });
});

// The logout link calls the API and then goes back to the front page
const logout = document.getElementById("nav-logout");
if (logout) {
  logout.addEventListener("click", async (event) => {
    event.preventDefault();
    await fetch("/api/logout");
    window.location.href = "/";
  });
}
