'use strict';
(()=>{
 let map=null,loaded=false,points=new Map(),language='',selected='',location=null,heading=null;
 const send=(type,value)=>window.WikipediaPlacesBridge.postMessage(JSON.stringify({type,value}));
 const coordinate=(v)=>Number.isFinite(v.lat)&&Number.isFinite(v.lon)&&Math.abs(v.lat)<=90&&Math.abs(v.lon)<=180;
 function viewport(){if(!loaded)return;const c=map.getCenter(),b=map.getBounds();send('viewport',{lat:c.lat,lon:((c.lng+180)%360+360)%360-180,zoom:map.getZoom(),latitudeSpan:b.getNorth()-b.getSouth(),longitudeSpan:Math.min(360,b.getEast()-b.getWest())});}
 function collection(){return {type:'FeatureCollection',features:[...points.values()].map(p=>({type:'Feature',id:p.pageId,geometry:{type:'Point',coordinates:[p.coordinates[0].lon,p.coordinates[0].lat]},properties:{id:p.pageId,title:p.title,image:'wiki-'+p.pageId,selected:p.title===selected}}))};}
 function draw(){if(!loaded)return;map.getSource('wiki-places').setData(collection());}
 function layers(){
  map.addSource('wiki-places',{type:'geojson',data:collection(),cluster:true,clusterMaxZoom:14,clusterRadius:42});
  map.addLayer({id:'wiki-clusters',type:'circle',source:'wiki-places',filter:['has','point_count'],paint:{'circle-color':'#3366cc','circle-radius':22,'circle-stroke-color':'#fff','circle-stroke-width':2}});
  map.addLayer({id:'wiki-cluster-count',type:'symbol',source:'wiki-places',filter:['has','point_count'],layout:{'text-field':'{point_count_abbreviated}','text-font':['Noto Sans Regular'],'text-size':13},paint:{'text-color':'#fff'}});
  map.addLayer({id:'wiki-marker',type:'circle',source:'wiki-places',filter:['!',['has','point_count']],paint:{'circle-color':['case',['get','selected'],'#14866d','#3366cc'],'circle-radius':['case',['get','selected'],23,18],'circle-stroke-width':2,'circle-stroke-color':'#fff'}});
  map.addLayer({id:'wiki-letter',type:'symbol',source:'wiki-places',filter:['!',['has','point_count']],layout:{'text-field':'W','text-font':['Noto Sans Regular'],'text-size':17,'text-allow-overlap':true},paint:{'text-color':'#fff'}});
  map.addLayer({id:'wiki-thumbnail',type:'symbol',source:'wiki-places',filter:['!',['has','point_count']],layout:{'icon-image':['get','image'],'icon-size':.5,'icon-allow-overlap':true}});
  map.on('click','wiki-clusters',e=>{const f=e.features?.[0];if(!f)return;map.easeTo({center:[e.lngLat.lng,e.lngLat.lat],zoom:Math.min(20,map.getZoom()+2)});});
  map.on('click','wiki-marker',e=>{const f=e.features?.[0];if(f){selected=f.properties.title;draw();send('select',Number(f.properties.id));}});
  map.on('click',e=>{if(!map.queryRenderedFeatures(e.point,{layers:['wiki-clusters','wiki-marker']}).length){selected='';draw();}});
 }
 function thumbnail(page){
  if(!page.thumbnail||map.hasImage('wiki-'+page.pageId))return;
  const id='wiki-'+page.pageId,image=new Image();image.crossOrigin='anonymous';
  image.onload=()=>{if(!map||!loaded||map.hasImage(id))return;try{const canvas=document.createElement('canvas');canvas.width=72;canvas.height=72;const ctx=canvas.getContext('2d'),size=Math.min(image.width,image.height);ctx.beginPath();ctx.arc(36,36,34,0,Math.PI*2);ctx.clip();ctx.drawImage(image,(image.width-size)/2,(image.height-size)/2,size,size,0,0,72,72);map.addImage(id,ctx.getImageData(0,0,72,72));}catch(_){/* The source label and marker remain usable when an image is unavailable. */}};
  image.src=page.thumbnail;
 }
 window.WikipediaPlaces={
  init(config){if(map)return;language=config.language;map=new maplibregl.Map({container:'map',style:config.dark?'openfreemap-dark.json':'openfreemap-light.json',center:[config.position.lon,config.position.lat],zoom:config.position.zoom,maxZoom:20,attributionControl:true});map.addControl(new maplibregl.NavigationControl({showCompass:true}),'top-right');map.on('load',()=>{loaded=true;layers();send('loaded',true);viewport();});map.on('moveend',viewport);map.on('error',e=>{send('error',String(e.error?.message||'Map resource unavailable').slice(0,400));});},
  review(config){
   if(map)return;
   const {topLeft,bottomRight}=config.data;
   if(!coordinate(topLeft)||!coordinate(bottomRight)||topLeft.lat<bottomRight.lat){send('error','Invalid article map bounds');return;}
   const east=topLeft.lon<bottomRight.lon?topLeft.lon+360:topLeft.lon;
   const bounds=[[bottomRight.lon,bottomRight.lat],[east,topLeft.lat]];
   const markers=config.data.pages.filter(p=>coordinate({lat:p.geoLat,lon:p.geoLon}));
   document.getElementById('map').setAttribute('aria-label','Year in Review article map');
   map=new maplibregl.Map({container:'map',style:config.dark?'openfreemap-dark.json':'openfreemap-light.json',bounds,
    fitBoundsOptions:{padding:16,maxZoom:20,duration:0},maxZoom:20,interactive:false,attributionControl:false});
   map.addControl(new maplibregl.AttributionControl({compact:true}),'bottom-left');
   map.on('error',event=>send('error',String(event.error?.message||'Map resource unavailable').slice(0,400)));
   map.once('load',()=>{
    loaded=true;
    const features=markers.map((page,i)=>({type:'Feature',geometry:{type:'Point',coordinates:[page.geoLon,page.geoLat]},properties:{image:'wiki-'+i}}));
    map.addSource('wiki-review',{type:'geojson',data:{type:'FeatureCollection',features}});
    map.addLayer({id:'wiki-review-pin',type:'circle',source:'wiki-review',paint:{'circle-radius':13,'circle-color':'#36c','circle-stroke-width':2,'circle-stroke-color':'#fff'}});
    map.addLayer({id:'wiki-review-letter',type:'symbol',source:'wiki-review',layout:{'text-field':'W','text-font':['Noto Sans Regular'],'text-size':14,'text-allow-overlap':true},paint:{'text-color':'#fff'}});
    map.addLayer({id:'wiki-review-photo',type:'symbol',source:'wiki-review',layout:{'icon-image':['get','image'],'icon-size':.36,'icon-allow-overlap':true}});
    if(config.images)markers.forEach((page,i)=>{
     if(/^https:\/\/(upload|thumb)\.wikimedia\.org\//.test(page.thumbnail||''))thumbnail({pageId:i,thumbnail:page.thumbnail});
    });
    map.once('idle',()=>send('review-ready',markers.length));
   });
  },
  pages(next,code,images){if(language!==code){points.clear();language=code;}for(const page of next){const c=page.coordinates?.[0];if(c&&coordinate(c)){points.delete(page.pageId);points.set(page.pageId,page);if(images)thumbnail(page);}}while(points.size>250){const id=points.keys().next().value;points.delete(id);if(map.hasImage('wiki-'+id))map.removeImage('wiki-'+id);}draw();},
  center(position,title){if(!map||!coordinate(position))return;selected=title||'';map.flyTo({center:[position.lon,position.lat],zoom:position.zoom,essential:false});draw();},
  locate(point){if(!map||!coordinate(point))return;if(!location){const element=document.createElement('div');element.className='wiki-user-location';element.setAttribute('aria-label','Your location');location=new maplibregl.Marker({element,rotationAlignment:'map'}).setLngLat([point.lon,point.lat]).addTo(map);}else location.setLngLat([point.lon,point.lat]);if(heading!==null){location.getElement().classList.add('has-heading');location.setRotation(heading);}},
  heading(degrees){if(!Number.isFinite(degrees))return;heading=((degrees%360)+360)%360;if(location){location.getElement().classList.add('has-heading');location.setRotation(heading);}},
  resize(){if(map)map.resize();}
 };
 send('ready',true);
})();
