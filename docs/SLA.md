# Service Level Agreement: ¿Who Knows?

This agreement describes what users of ¿Who Knows? can expect from the service.

## Scope

- The search engine at the domain listed in `repositories.py`: the web pages (`/`, `/weather`, `/login`, `/register`) and the API (`/api/search`, `/api/weather`, `/api/login`, `/api/register`, `/api/logout`).
- Not covered: the content of the pages that the search results link to, and the weather data from Open-Meteo.
- The service runs until the end of the exam period in January 2027.

## Performance metrics

| Metric | Target | Measured by |
|---|---|---|
| Availability | 99 % per month (about 7 hours of downtime) | Postman monitor, every hour |
| Response time, `/api/search`, `/api/weather`, `/api/logout` | under 6 seconds | Grafana, 95th percentile |
| Response time, all other routes | under 10 seconds | Grafana, 95th percentile |
| Server errors (5xx) | under 1 % of requests | Grafana |

Planned maintenance is not counted as downtime. Deploys normally take under a minute.

## Response and resolution

| Severity | Example | First response | Resolution target |
|---|---|---|---|
| Critical | Site down, data leak | 4 hours | 24 hours |
| High | Login or search broken | 1 working day | 3 working days |
| Low | Layout problem, wrong text | 3 working days | Next release |

Problems are reported as issues in the GitHub repository or in GitHub Discussions.

## Security

- All traffic uses HTTPS. HTTP is redirected to HTTPS.
- Passwords are stored as bcrypt hashes, never in plain text.
- SQL queries are parameterized.
- The server only allows SSH with keys. fail2ban blocks repeated failed logins, and the firewall only opens ports 22, 80 and 443.
- Every pull request is scanned (CodeQL and Trivy).
- After a data breach, affected users are informed and must change their password before they can use the site again.

## Compliance

- The only personal data stored is username, email and password hash. Searches are logged without user information.
- Users can ask to have their account deleted by creating an issue. It is deleted within 30 days.
- No data is shared with third parties. The weather forecast is fetched by the server, so Open-Meteo never sees the users.
