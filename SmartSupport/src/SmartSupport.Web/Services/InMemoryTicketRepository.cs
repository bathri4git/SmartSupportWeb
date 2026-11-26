using System.Collections.Concurrent;
using SmartSupport.Web.Models;

namespace SmartSupport.Web.Services;

public sealed class InMemoryTicketRepository : ITicketRepository
{
    private readonly ConcurrentBag<(string TicketId, TicketDraft Draft, DateTimeOffset CreatedAt)> _createdTickets = [];
    private int _sequence;

    private static readonly IReadOnlyList<HistoricalTicket> SampleResolvedTickets =
    [
        new()
        {
            TicketId = "INC-1001",
            Title = "Unable to log in after password reset due to cached Windows credentials",
            Description = "User reset their corporate Active Directory password via self-service portal but Outlook, Teams, and internal web apps keep prompting or failing login with invalid password.",
            Category = "Login",
            Application = "Microsoft 365 / Windows Workstation",
            Environment = "Production",
            RootCause = "Stale Windows Credential Manager and desktop token cache holding the previous password.",
            Resolution = "Open Windows Credential Manager, remove saved corporate/Office credentials, lock and unlock the workstation with the new password, and sign in again.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1002",
            Title = "Unable to log in after password reset - Active Directory account locked out",
            Description = "Immediately after resetting password, user receives 'Your account is locked' error when trying to authenticate to SSO and desktop applications.",
            Category = "Account lock",
            Application = "Enterprise SSO / Active Directory",
            Environment = "Production",
            RootCause = "A mobile device or mapped network drive repeatedly attempted authentication with the old password after reset, triggering account lockout.",
            Resolution = "Verify account lockout status in Active Directory, contact Service Desk for an account unlock, and update the saved password on any connected mobile email profile.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1003",
            Title = "Unable to log in after password reset because of expired application session",
            Description = "After password reset, user sees authentication loop or HTTP 401 session expired error when accessing the HR and Expense portal in Chrome.",
            Category = "Password reset",
            Application = "HR & Expense Portal",
            Environment = "Production",
            RootCause = "Existing browser SSO cookies and expired application session tokens conflicted with the newly issued password claim.",
            Resolution = "Sign out completely from all portal tabs, clear browser cookies and cached site data for the SSO and portal domains, restart the browser, and authenticate again.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1004",
            Title = "Unable to log in after password reset - incorrect authentication domain entered",
            Description = "User successfully changed password and tried logging in to ERP client and remote portal, receiving invalid username or password error.",
            Category = "Login",
            Application = "ERP Financial Suite",
            Environment = "Production",
            RootCause = "User entered only the short username or a legacy domain prefix instead of the required corporate UPN/authentication domain.",
            Resolution = "Authenticate using the full corporate email/UPN format with the configured corporate authentication domain rather than a legacy local or short domain prefix.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1005",
            Title = "Password reset confirmation email not arriving in external inbox",
            Description = "Contractor requested a self-service password reset link but did not receive the verification code after 15 minutes.",
            Category = "Password reset",
            Application = "Identity Self-Service Portal",
            Environment = "Production",
            RootCause = "Recovery email attribute in the identity directory pointed to an outdated personal address.",
            Resolution = "Verify user identity through Service Desk manager approval, update the recovery email attribute in the directory, and resend the reset link.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1006",
            Title = "Repeated account lockouts every morning after laptop wake",
            Description = "User account locks out within 10 minutes of logging in each morning even though they only sign in once.",
            Category = "Account lock",
            Application = "Active Directory",
            Environment = "Production",
            RootCause = "A scheduled background task or disconnected Windows mapped drive was configured with old stored credentials.",
            Resolution = "Disconnect stale mapped drives, clear old entries in Windows Credential Manager, and re-authenticate mapped resources with current credentials.",
            ResolutionVerified = true,
            ReopenCount = 1
        },
        new()
        {
            TicketId = "INC-1007",
            Title = "Corporate Wi-Fi drops intermittently in Building B third floor",
            Description = "Laptop disconnects from corporate wireless network every 20 minutes with 'No internet, secured' status.",
            Category = "Network connectivity",
            Application = "Corporate Wi-Fi",
            Environment = "Production",
            RootCause = "Local wireless access point controller channel interference and outdated laptop WLAN driver.",
            Resolution = "Update the wireless adapter driver to the approved enterprise baseline and switch to the standard corporate SSID profile.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1008",
            Title = "VPN client stuck at 'Connecting' from home network",
            Description = "Remote employee cannot establish VPN tunnel; client hangs at 40% connecting and times out after 60 seconds.",
            Category = "VPN",
            Application = "GlobalProtect VPN",
            Environment = "Production",
            RootCause = "Stale VPN gateway certificate cache and conflicting local split-tunnel DNS entry.",
            Resolution = "Refresh the VPN portal connection configuration, sign out and back into MFA prompt, and reconnect to the primary regional gateway.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1009",
            Title = "VPN connects but internal intranet hostnames do not resolve",
            Description = "VPN shows connected status, yet internal apps return DNS_PROBE_FINISHED_NXDOMAIN.",
            Category = "VPN",
            Application = "GlobalProtect VPN",
            Environment = "Production",
            RootCause = "Custom IPv6 DNS server on home router took precedence over corporate VPN DNS suffix.",
            Resolution = "Reset the network adapter DNS settings to automatic/DHCP and reconnect the VPN client so corporate DNS suffixes apply.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1010",
            Title = "Order Management Portal throws HTTP 500 on invoice export",
            Description = "Clicking Export PDF on monthly invoices produces a 500 Internal Server Error for multi-page orders.",
            Category = "Application error",
            Application = "Order Management Portal",
            Environment = "Production",
            RootCause = "PDF rendering worker ran out of temporary disk space on the application node.",
            Resolution = "Clear orphaned temporary render artifacts on the application server and recycle the PDF worker pool.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1011",
            Title = "CRM dashboard takes over 30 seconds to load customer timeline",
            Description = "Sales representatives experience severe slowdown when opening accounts with large activity histories.",
            Category = "Application performance",
            Application = "Enterprise CRM",
            Environment = "Production",
            RootCause = "Unbounded timeline query loading 5 years of historical notes without pagination.",
            Resolution = "Enable default 90-day timeline pagination filter in user workspace preferences while backend index optimization is deployed.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1012",
            Title = "Build artifact server unreachable with 503 Service Unavailable",
            Description = "Developers receive 503 errors when pulling internal NuGet packages from the artifact host.",
            Category = "Server unavailable",
            Application = "Internal Artifact Registry",
            Environment = "Staging",
            RootCause = "Reverse proxy upstream health check failed because the artifact service stopped after OS maintenance.",
            Resolution = "Start the artifact registry service on the host node and verify reverse proxy upstream health checks pass.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1013",
            Title = "Reporting database query timeout during morning ETL window",
            Description = "Finance BI reports fail with 'Execution Timeout Expired' between 07:00 and 07:45 UTC.",
            Category = "Database",
            Application = "Analytics Data Warehouse",
            Environment = "Production",
            RootCause = "Concurrent read-heavy dashboard queries contended with the unpartitioned morning ETL batch lock.",
            Resolution = "Switch BI report connection profile to the read-replica endpoint and re-run the report.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1014",
            Title = "Unable to install Visual Studio Build Tools via Company Portal",
            Description = "Software Center installation fails with 'Insufficient privileges or pending reboot required'.",
            Category = "Software installation",
            Application = "Company Software Portal",
            Environment = "Production",
            RootCause = "A pending Windows security update reboot blocked the installer package mutex.",
            Resolution = "Restart the workstation to complete pending OS updates, then retry the installation from the Company Software Portal.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1015",
            Title = "Monthly security patch fails at 35% and rolls back on laptop",
            Description = "Windows cumulative update repeatedly fails during restart and reverts changes.",
            Category = "Patching",
            Application = "Windows Update / Endpoint Management",
            Environment = "Production",
            RootCause = "Corrupted local Windows Update software distribution cache.",
            Resolution = "Run the approved endpoint patching repair action from Endpoint Support tools and re-trigger update evaluation.",
            ResolutionVerified = true,
            ReopenCount = 1
        },
        new()
        {
            TicketId = "INC-1016",
            Title = "Edge browser freezes when opening multiple SharePoint spreadsheets",
            Description = "Microsoft Edge becomes unresponsive when 4 or more SharePoint tabs are open simultaneously.",
            Category = "Browser",
            Application = "Microsoft Edge",
            Environment = "Production",
            RootCause = "Hardware graphics acceleration conflict with an outdated GPU driver and third-party extension.",
            Resolution = "Disable unapproved browser extensions, clear cached images/files, and restart Microsoft Edge.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1017",
            Title = "Outlook desktop client stuck on 'Disconnected' while webmail works",
            Description = "Outlook shows 'Need Password' or 'Disconnected' in status bar even though Outlook on the web works normally.",
            Category = "Email",
            Application = "Microsoft Outlook",
            Environment = "Production",
            RootCause = "Corrupted local Outlook OST profile token and cached modern authentication state.",
            Resolution = "Sign out of Office account in Outlook File > Office Account, clear cached Office credentials in Credential Manager, and sign back in.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1018",
            Title = "Request read/write access to Q4 Finance Audit workspace",
            Description = "New financial analyst requires contributor permissions to the Q4 Finance Audit application workspace.",
            Category = "Access request",
            Application = "Finance Audit Workspace",
            Environment = "Production",
            RootCause = "User had not yet been added to the approved RBAC security group for Q4 Finance Audit.",
            Resolution = "Obtain manager approval on the access request and add the user to the Finance-Audit-Contributors security group.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1019",
            Title = "Access denied when opening Finance shared network folder",
            Description = "Navigating to the departmental shared drive returns 'Windows cannot access \\\\fileserver\\finance-ops - You do not have permission'.",
            Category = "File-share access",
            Application = "Corporate File Server",
            Environment = "Production",
            RootCause = "User recently transferred departments and still held old group memberships without the new share ACL group.",
            Resolution = "Confirm manager approval for Finance-Ops share access, add user to the share security group, and have the user sign out and back in to refresh Kerberos group tokens.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1020",
            Title = "Cannot print to floor 4 multifunction printer after driver push",
            Description = "Print jobs remain stuck in spooler queue with 'Error - Printing' status on floor 4.",
            Category = "Application error",
            Application = "Enterprise Print Queue",
            Environment = "Production",
            RootCause = "Print spooler service hung after an interrupted printer queue update.",
            Resolution = "Remove the stalled print queue, clear pending documents, and re-add the floor 4 network printer from the print directory.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1021",
            Title = "Staging API gateway returning 502 Bad Gateway after deployment",
            Description = "QA automation tests fail against staging API gateway with 502 responses on all endpoints.",
            Category = "Server unavailable",
            Application = "API Gateway",
            Environment = "Staging",
            RootCause = "Target backend service port mismatch in the staging deployment manifest.",
            Resolution = "Roll back or correct the backend container port mapping in the staging service configuration and verify health endpoint returns 200 OK.",
            ResolutionVerified = true,
            ReopenCount = 0
        },
        new()
        {
            TicketId = "INC-1022",
            Title = "SSO login prompt loops endlessly in Incognito and standard browser",
            Description = "Every login attempt redirects back to the identity provider login screen without an error message.",
            Category = "Login",
            Application = "Enterprise SSO",
            Environment = "Production",
            RootCause = "Workstation system clock drifted by more than 5 minutes, causing SAML token timestamp validation failure.",
            Resolution = "Synchronize the workstation system time with the corporate NTP time server and retry SSO login.",
            ResolutionVerified = true,
            ReopenCount = 0
        }
    ];

    public Task<IReadOnlyList<HistoricalTicket>> GetResolvedTicketsAsync(
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();
        return Task.FromResult(SampleResolvedTickets);
    }

    public Task<string> CreateTicketAsync(
        TicketDraft draft,
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();

        var nextNumber = Interlocked.Increment(ref _sequence);
        var ticketId = $"INC-{DateTime.UtcNow:yyyyMMdd}-{nextNumber:D4}";
        _createdTickets.Add((ticketId, draft.Clone(), DateTimeOffset.UtcNow));

        return Task.FromResult(ticketId);
    }
}