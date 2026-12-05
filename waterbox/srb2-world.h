/* srb2-world.h - the Objects and Level memory areas (srb2-world.c) */
#ifndef SRB2_WORLD_H
#define SRB2_WORLD_H

#include <stddef.h>

#define SRB2_WORLD_DOMAINS 2

/* after every step: copy the level's objects and layout into their blocks */
void srb2_world_update(void);

/* memory area i of the two: 0 Objects, 1 Level */
const char *srb2_world_domain_name(int i);
unsigned char *srb2_world_domain_ptr(int i);
long long srb2_world_domain_size(int i);

/* append their properties to the table being written at json + *n; each
 * entry starts with a comma */
void srb2_world_properties(char *json, size_t size, int *n);

#endif
