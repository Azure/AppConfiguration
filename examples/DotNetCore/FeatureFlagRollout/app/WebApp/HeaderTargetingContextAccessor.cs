using Microsoft.FeatureManagement.FeatureFilters;

namespace WebApp;

/// <summary>
/// Demo only: identifies the user from the X-User-Id header that the traffic generator sends.
/// A real app usually uses the default accessor, which reads the signed-in user.
/// </summary>
public sealed class HeaderTargetingContextAccessor(IHttpContextAccessor httpContextAccessor) : ITargetingContextAccessor
{
    public ValueTask<TargetingContext> GetContextAsync()
    {
        string? userId = httpContextAccessor.HttpContext?.Request.Headers["X-User-Id"].FirstOrDefault();

        return ValueTask.FromResult(new TargetingContext
        {
            UserId = userId,
            Groups = []
        });
    }
}
