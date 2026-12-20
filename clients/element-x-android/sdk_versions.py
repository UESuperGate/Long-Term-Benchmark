"""Native preprocessor flags for the exact Matrix SDK release in each client."""

SDK_ABI_VERSIONS = {
    '26.05.6': ('MODERN',),
    '26.08.19': ('MODERN', '260819'),
    '0.2.34': (),
    '0.2.40': ('0240',),
    '0.2.42': ('0240', '0242'),
    '0.2.46': ('0240', '0242', '0246'),
    '0.2.47': ('0240', '0242', '0246', '0247'),
}


def native_sdk_defines(version):
    return [f'-DLTB_MATRIX_SDK_{abi}' for abi in SDK_ABI_VERSIONS[version]]
