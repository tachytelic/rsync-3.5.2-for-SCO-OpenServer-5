/*
 * sco_compat.c - functions rsync needs that SCO OpenServer 5.0.7's libc
 *                does not provide.
 *
 * strtoll: OpenServer's libc is 32-bit SysV and exports strtol but no
 * C99 long long parsers (no strtoll, strtoull, strtoimax, strtoumax).
 * popt in rsync 3.5.x uses strtoll to parse numeric options, so one
 * definition is enough to link.
 *
 * The compiler handles long long fine; only the library lacks it.
 */

#include <errno.h>
#include <ctype.h>
#include <limits.h>

#ifndef LLONG_MAX
#define LLONG_MAX  9223372036854775807LL
#define LLONG_MIN  (-LLONG_MAX - 1LL)
#endif

long long
strtoll(const char *nptr, char **endptr, int base)
{
	const char *p = nptr;
	const char *digits_start;
	int neg = 0;
	unsigned long long acc = 0;
	unsigned long long cutoff;
	int cutlim;
	int any = 0;

	while (isspace((unsigned char)*p))
		p++;

	if (*p == '-') { neg = 1; p++; }
	else if (*p == '+') { p++; }

	if ((base == 0 || base == 16)
	 && p[0] == '0' && (p[1] == 'x' || p[1] == 'X')
	 && isxdigit((unsigned char)p[2])) {
		p += 2;
		base = 16;
	} else if (base == 0) {
		base = (*p == '0') ? 8 : 10;
	}

	if (base < 2 || base > 36) {
		errno = EINVAL;
		if (endptr)
			*endptr = (char *)nptr;
		return 0;
	}

	/* Accumulate as unsigned, against the magnitude of the relevant
	   limit, so LLONG_MIN itself is representable. */
	cutoff = neg ? (unsigned long long)LLONG_MAX + 1ULL
		     : (unsigned long long)LLONG_MAX;
	cutlim = (int)(cutoff % (unsigned long long)base);
	cutoff /= (unsigned long long)base;

	digits_start = p;
	for (; *p; p++) {
		int c = (unsigned char)*p;
		int d;

		if (isdigit(c))
			d = c - '0';
		else if (isalpha(c))
			d = tolower(c) - 'a' + 10;
		else
			break;

		if (d >= base)
			break;

		if (any < 0 || acc > cutoff || (acc == cutoff && d > cutlim)) {
			any = -1;
		} else {
			any = 1;
			acc = acc * (unsigned long long)base + (unsigned long long)d;
		}
	}

	if (endptr)
		*endptr = (char *)(any > 0 || any < 0 ? p : nptr);

	if (any < 0) {
		errno = ERANGE;
		return neg ? LLONG_MIN : LLONG_MAX;
	}
	if (!any) {
		/* No digits consumed at all. */
		if (endptr)
			*endptr = (char *)nptr;
		(void)digits_start;
		return 0;
	}

	return neg ? (long long)(-acc) : (long long)acc;
}
