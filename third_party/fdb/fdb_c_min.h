#ifndef FDB_C_MIN_H
#define FDB_C_MIN_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define FDB_API_VERSION 740

typedef int fdb_error_t;
typedef int fdb_bool_t;

typedef struct FDB_future FDBFuture;
typedef struct FDB_database FDBDatabase;
typedef struct FDB_transaction FDBTransaction;

#pragma pack(push, 4)
typedef struct keyvalue {
    const uint8_t* key;
    int key_length;
    const uint8_t* value;
    int value_length;
} FDBKeyValue;
#pragma pack(pop)

typedef enum {
    FDB_STREAMING_MODE_WANT_ALL = -2,
    FDB_STREAMING_MODE_ITERATOR = -1,
    FDB_STREAMING_MODE_EXACT = 0,
    FDB_STREAMING_MODE_SMALL = 1,
    FDB_STREAMING_MODE_MEDIUM = 2,
    FDB_STREAMING_MODE_LARGE = 3,
    FDB_STREAMING_MODE_SERIAL = 4
} FDBStreamingMode;

typedef enum {
    FDB_TR_OPTION_READ_YOUR_WRITES_DISABLE = 51,
    FDB_TR_OPTION_SNAPSHOT_RYW_ENABLE = 26,
    FDB_TR_OPTION_ACCESS_SYSTEM_KEYS = 301,
    FDB_TR_OPTION_READ_SYSTEM_KEYS = 302,
    FDB_TR_OPTION_TIMEOUT = 500,
    FDB_TR_OPTION_RETRY_LIMIT = 501,
    FDB_TR_OPTION_MAX_RETRY_DELAY = 502,
    FDB_TR_OPTION_SIZE_LIMIT = 503
} FDBTransactionOption;

fdb_error_t fdb_select_api_version_impl(int runtime_version, int header_version);
static inline fdb_error_t fdb_select_api_version(int version) {
    return fdb_select_api_version_impl(version, FDB_API_VERSION);
}

const char* fdb_get_error(fdb_error_t code);

typedef enum {
    FDB_NET_OPTION_EXTERNAL_CLIENT_DIRECTORY = 41
} FDBNetworkOption;

fdb_error_t fdb_network_set_option(FDBNetworkOption option,
                                   const uint8_t* value,
                                   int value_length);
fdb_error_t fdb_setup_network(void);
fdb_error_t fdb_run_network(void);
fdb_error_t fdb_stop_network(void);

typedef enum {
    FDB_DB_OPTION_LOCATION_CACHE_SIZE = 10,
    FDB_DB_OPTION_MAX_WATCHES = 20,
    FDB_DB_OPTION_TRANSACTION_TIMEOUT = 500,
    FDB_DB_OPTION_TRANSACTION_RETRY_LIMIT = 501,
    FDB_DB_OPTION_TRANSACTION_SIZE_LIMIT = 503
} FDBDatabaseOption;

fdb_error_t fdb_create_database(const char* cluster_file_path, FDBDatabase** out_database);
fdb_error_t fdb_create_database_from_connection_string(const char* connection_string, FDBDatabase** out_database);
fdb_error_t fdb_database_set_option(FDBDatabase* d,
                                    FDBDatabaseOption option,
                                    const uint8_t* value,
                                    int value_length);
void fdb_database_destroy(FDBDatabase* d);

fdb_error_t fdb_database_create_transaction(FDBDatabase* d, FDBTransaction** out_transaction);
void fdb_transaction_destroy(FDBTransaction* tr);

fdb_error_t fdb_transaction_set_option(FDBTransaction* tr,
                                       FDBTransactionOption option,
                                       const uint8_t* value,
                                       int value_length);

FDBFuture* fdb_transaction_get(FDBTransaction* tr,
                               const uint8_t* key_name,
                               int key_name_length,
                               fdb_bool_t snapshot);

FDBFuture* fdb_transaction_get_range(FDBTransaction* tr,
                                     const uint8_t* begin_key_name, int begin_key_name_length,
                                     fdb_bool_t begin_or_equal, int begin_offset,
                                     const uint8_t* end_key_name, int end_key_name_length,
                                     fdb_bool_t end_or_equal, int end_offset,
                                     int limit, int target_bytes,
                                     FDBStreamingMode mode, int iteration,
                                     fdb_bool_t snapshot, fdb_bool_t reverse);

typedef enum {
    FDB_MUTATION_TYPE_ADD = 2,
    FDB_MUTATION_TYPE_BIT_AND = 6,
    FDB_MUTATION_TYPE_BIT_OR = 7,
    FDB_MUTATION_TYPE_BIT_XOR = 8,
    FDB_MUTATION_TYPE_MAX = 12,
    FDB_MUTATION_TYPE_MIN = 13
} FDBMutationType;

void fdb_transaction_set(FDBTransaction* tr,
                         const uint8_t* key_name, int key_name_length,
                         const uint8_t* value, int value_length);

void fdb_transaction_atomic_op(FDBTransaction* tr,
                               const uint8_t* key_name, int key_name_length,
                               const uint8_t* param, int param_length,
                               FDBMutationType operation_type);

void fdb_transaction_clear(FDBTransaction* tr,
                           const uint8_t* key_name, int key_name_length);

void fdb_transaction_clear_range(FDBTransaction* tr,
                                 const uint8_t* begin_key_name, int begin_key_name_length,
                                 const uint8_t* end_key_name, int end_key_name_length);

FDBFuture* fdb_transaction_commit(FDBTransaction* tr);
FDBFuture* fdb_transaction_on_error(FDBTransaction* tr, fdb_error_t error);

typedef void (*FDBCallback)(FDBFuture* future, void* callback_parameter);

fdb_error_t fdb_future_block_until_ready(FDBFuture* f);
fdb_error_t fdb_future_set_callback(FDBFuture* f,
                                    FDBCallback callback,
                                    void* callback_parameter);
fdb_error_t fdb_future_get_error(FDBFuture* f);
fdb_error_t fdb_future_get_value(FDBFuture* f,
                                 fdb_bool_t* out_present,
                                 const uint8_t** out_value,
                                 int* out_value_length);
fdb_error_t fdb_future_get_keyvalue_array(FDBFuture* f,
                                          const FDBKeyValue** out_kv,
                                          int* out_count,
                                          fdb_bool_t* out_more);
void fdb_future_destroy(FDBFuture* f);

#ifdef __cplusplus
}
#endif

#endif // FDB_C_MIN_H
