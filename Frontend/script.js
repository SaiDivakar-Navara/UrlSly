
const API_URL = "https://a1b2c3d4e5.execute-api.ap-south-1.amazonaws.com";

const form = document.getElementById("shorten-form");
const longUrlInput = document.getElementById("long-url");
const submitBtn = document.getElementById("submit-btn");
const errorBox = document.getElementById("error");
const resultBox = document.getElementById("result");
const shortUrlLink = document.getElementById("short-url");
const copyBtn = document.getElementById("copy-btn");

function showError(message) {
  errorBox.textContent = message;
  errorBox.hidden = false;
  resultBox.hidden = true;
}

function showResult(shortUrl) {
  shortUrlLink.href = shortUrl;
  shortUrlLink.textContent = shortUrl;
  resultBox.hidden = false;
  errorBox.hidden = true;
}

form.addEventListener("submit", async (event) => {
  event.preventDefault();

  if (!API_URL) {
    showError("API URL is not configured. Check config.js.");
    return;
  }

  const payload = { url: longUrlInput.value.trim() };

  submitBtn.disabled = true;
  submitBtn.textContent = "Shortening...";

  try {
    const response = await fetch(`${API_URL}/shorten`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });

    const data = await response.json().catch(() => ({}));

    if (!response.ok) {
      showError(data.error || `Request failed (${response.status})`);
      return;
    }

    // Adjust these field names to match what YOUR Lambda returns
    const shortUrl = data.short_url || `${API_URL}/${data.short_code}`;
    showResult(shortUrl);
  } catch (err) {
    showError("Could not reach the API. Check the URL and CORS settings.");
    console.error(err);
  } finally {
    submitBtn.disabled = false;
    submitBtn.textContent = "Shorten";
  }
});

copyBtn.addEventListener("click", async () => {
  try {
    await navigator.clipboard.writeText(shortUrlLink.textContent);
    copyBtn.textContent = "Copied!";
    setTimeout(() => (copyBtn.textContent = "Copy"), 1500);
  } catch {
    copyBtn.textContent = "Failed";
  }
});