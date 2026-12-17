// Sends the login, register and change password forms to the JSON API,
// then goes to the next page or shows the error message.
document.querySelectorAll("form[data-next]").forEach((form) => {
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    const response = await fetch(form.action, {
      method: "POST",
      body: new URLSearchParams(new FormData(form)),
    });
    const body = await response.json();
    if (response.ok) {
      window.location.href = form.dataset.next;
      return;
    }
    const message = body.message || body.detail.map((d) => `${d.loc.at(-1)}: ${d.msg}`).join(", ");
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
