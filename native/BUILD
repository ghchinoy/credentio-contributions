# Copyright 2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

load("@rules_cc//cc:defs.bzl", "cc_binary", "cc_library")

package(default_visibility = ["//visibility:public"])

cc_library(
    name = "credentio_c",
    srcs = ["credentio_c.cc"],
    hdrs = ["credentio_c.h"],
    deps = [
        "//claim:local_signer",
        "//crypto:crypto_read_handler",
        "//crypto:crypto_write_handler",
        "//crypto:hash",
        "//crypto:templated_crypto_write_handler",
        "//crypto/default:default_crypto_read_handler",
        "//crypto/default:hasher",
        "//crypto/default:pem",
        "//formats:core_media_type_assessor",
        "//formats/bmff:writer",
        "//formats/gif:writer",
        "//formats/id3:writer",
        "//formats/jpeg:writer",
        "//formats/pdf:writer",
        "//formats/png:writer",
        "//formats/riff:writer",
        "//formats/tiff:writer",
        "//formats/zip:writer",
        "//generator",
        "//generator:generator_factory",
        "//generator:generator_options",
        "//proto:generator_cc_proto",
        "//testing:local_key_crypto_write_handler",
        "//utils:crjson",
        "//utils:media_type",
        "//utils:media_type_assessor",
        "//validator:asset_validator_impl",
        "//validator:result",
        "//validator:validator_options",
        "@abseil-cpp//absl/status",
        "@abseil-cpp//absl/status:statusor",
        "@abseil-cpp//absl/strings",
        "@nlohmann_json//:json",
        "@riegeli//riegeli/bytes:cfile_reader",
        "@riegeli//riegeli/bytes:cfile_writer",
        "@riegeli//riegeli/bytes:reader",
        "@riegeli//riegeli/bytes:string_reader",
        "@riegeli//riegeli/bytes:string_writer",
        "@riegeli//riegeli/bytes:writer",
    ],
    alwayslink = True,
)

# Monolithic shared library for Python (cffi/ctypes) and Go (cgo)
cc_binary(
    name = "libcredentio_c",
    deps = [":credentio_c"],
    linkshared = True,
)
