/* libFuzzer harness for agnes: load the input as iNES data and emulate a few frames. */
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "agnes.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (size == 0) {
        return 0;
    }

    /* agnes keeps a pointer into the iNES buffer for the emulator's lifetime,
     * so hand it a heap copy that stays alive until agnes_destroy. */
    uint8_t *ines = (uint8_t *)malloc(size);
    if (!ines) {
        return 0;
    }
    memcpy(ines, data, size);

    agnes_t *agnes = agnes_make();
    if (agnes) {
        if (agnes_load_ines_data(agnes, ines, size)) {
            for (int i = 0; i < 2; i++) {
                if (!agnes_next_frame(agnes)) {
                    break;
                }
            }
        }
        agnes_destroy(agnes);
    }

    free(ines);
    return 0;
}
