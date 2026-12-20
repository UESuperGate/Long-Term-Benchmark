const path=require('path');
const root=path.resolve(__dirname,'../../..'),upstream=path.join(root,'_sources/wordpress-gutenberg-mobile-v11070/gutenberg');
const modules=path.join(upstream,'node_modules'),webpack=require(path.join(modules,'webpack'));
module.exports={
 mode:'production',devtool:false,entry:path.join(__dirname,'index.jsx'),
 output:{path:path.join(root,'clients/wordpress-android/harmony/entry/src/main/resources/rawfile/block-editor'),filename:'editor.js',publicPath:'',assetModuleFilename:'assets/[name].[contenthash][ext]'},
 resolve:{modules:[modules,'node_modules'],extensions:['.js','.jsx','.json'],fallback:{fs:false,path:false}},
 resolveLoader:{modules:[modules]},
 module:{rules:[
  {test:/\.jsx$/,include:__dirname,use:{loader:'babel-loader',options:{babelrc:false,configFile:false,presets:[[require.resolve('@babel/preset-react',{paths:[upstream]}),{runtime:'classic'}]]}}},
  {test:/\.css$/,use:['style-loader','css-loader']},
  {test:/\.(woff2?|ttf|eot|png|jpg|gif|svg)$/,type:'asset/resource'}
 ]},
 optimization:{minimize:false},plugins:[new webpack.DefinePlugin({'process.env.NODE_ENV':JSON.stringify('production'),'process.env.IS_GUTENBERG_PLUGIN':'true','process.env.SCRIPT_DEBUG':'false',IS_GUTENBERG_PLUGIN:'true',SCRIPT_DEBUG:'false'}),new webpack.ProvidePlugin({process:require.resolve('process/browser',{paths:[upstream]})})],performance:{hints:false},stats:'errors-warnings'
};
