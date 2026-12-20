#include <network/netmanager/net_connection.h>
#include <stdio.h>

int main(void) {
    int32_t present=-1,metered=-1;
    NetConn_NetHandle handle={0};
    NetConn_NetCapabilities caps={0};
    int has_rc=OH_NetConn_HasDefaultNet(&present);
    int default_rc=OH_NetConn_GetDefaultNet(&handle);
    int meter_rc=OH_NetConn_IsDefaultNetMetered(&metered);
    int caps_rc=default_rc==0?OH_NetConn_GetNetCapabilities(&handle,&caps):-1;
    printf("{\"hasDefaultReturnCode\":%d,\"hasDefaultNet\":%d,\"defaultReturnCode\":%d,\"meteredReturnCode\":%d,\"isMetered\":%d,\"capabilitiesReturnCode\":%d,\"bearerTypes\":[",has_rc,present,default_rc,meter_rc,metered,caps_rc);
    if(caps_rc==0 && caps.bearerTypesSize>=0 && caps.bearerTypesSize<=NETCONN_MAX_BEARER_TYPE_SIZE)
        for(int i=0;i<caps.bearerTypesSize;i++)printf("%s%d",i?",":"",caps.bearerTypes[i]);
    printf("],\"capabilities\":[");
    if(caps_rc==0 && caps.netCapsSize>=0 && caps.netCapsSize<=NETCONN_MAX_CAP_SIZE)
        for(int i=0;i<caps.netCapsSize;i++)printf("%s%d",i?",":"",caps.netCaps[i]);
    printf("],\"wifiEnum\":%d,\"ethernetEnum\":%d,\"unmeteredEnum\":%d}\n",NETCONN_BEARER_WIFI,NETCONN_BEARER_ETHERNET,NETCONN_NET_CAPABILITY_NOT_METERED);
    return 0;
}
